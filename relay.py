"""One paired viewer at a time. No public relay or retained media."""
import argparse
import asyncio
import json
import logging
import os
from pathlib import Path
import signal
import shutil
import ssl
import sys
import struct
import time
import urllib.parse

from aiohttp import web
from pairing import Devices, Auth, HOME
import mac_session
import qrcode

from media import BH, MIC, CAPTURE, VIEW_TIMEOUT, Screen, Voice, output_device


class Session:
    def __init__(self, screen, voice):
        self.video, self.voice = screen, voice
        self.finished = asyncio.Event()
        self.last_crop = 0.
        self.skydive = None
        self.click = None
        self.last_click_beacon = 0
        self.lock_check = None
        self.lock_notice = None
        self.tailnet_ip = None
        self.last_action = 0.
        self.last_action_beacon = 0
        self.started = self.pong = time.monotonic()
        self.last_pong_beacon = 0
        self.timed_out = False

    def end(self):
        self.voice.mute()
        self.finished.set()

    def receive(self, raw):
        if not isinstance(raw,str) or len(raw)>256 or self.finished.is_set():
            return
        if self.lock_check and self.lock_check():
            return
        try:
            m = json.loads(raw)
        except (ValueError,RecursionError):
            return
        if not isinstance(m,dict):
            return
        kind, press, beacon = m.get("type"),m.get("press"),m.get("beacon")
        if kind == "close":
            self.end()
        elif kind == "pong" and self.voice.recent(beacon) and beacon > self.last_pong_beacon:
            # Delayed video may still be making progress. Voice.keep independently
            # enforces the much shorter microphone lease.
            self.last_pong_beacon = beacon
            self.pong = time.monotonic()
            self.voice.keep(press,beacon)
        elif kind == "down":
            accepted = self.voice.begin(press,beacon)
            self.send(type="gate",press=self.voice.id if accepted else 0,denied=0 if accepted else press)
        elif kind == "up" and press == self.voice.id:
            self.voice.mute()
            self.send(type="gate",press=0)
        elif kind == "skydive" and self.skydive and self.video.frames:
            action = m.get("action")
            if action not in ("open", "listen", "end", "shortcut"):
                return
            now = time.monotonic()
            if not self.voice.fresh(beacon) or beacon <= self.last_action_beacon or now-self.last_action < .65:
                self.send(type="skydive", action=action, ok=False, message="请求已过期或过于频繁，请稍后再试。")
                return
            self.last_action, self.last_action_beacon = now, beacon
            self.skydive(self,action)
        elif kind == "click" and self.click and self.video.frames and self.acked:
            x, y = m.get("x"), m.get("y")
            if (not self.voice.fresh(beacon) or beacon <= self.last_click_beacon
                    or self.voice.id or time.monotonic()-self.last_crop < .30
                    or not all(type(n) in (int, float) and 0 <= n <= 1 for n in (x, y))):
                return
            self.last_click_beacon = beacon
            cx, cy, zoom = self.video.rect
            self.click(cx + (x - .5)/zoom, cy + (y - .5)/zoom)
        elif kind == "view" and time.monotonic()-self.last_crop >= .08:
            self.video.crop(m.get("x"),m.get("y"),m.get("zoom"))
            self.last_crop = time.monotonic()
            self.send(type="view",rect=self.video.rect)
        elif kind == "key" and time.monotonic()-self.video.last_key > .25:
            self.video.command("key")

    async def monitor(self):
        try:
            while not self.finished.is_set():
                now = time.monotonic()
                if self.lock_check and self.lock_check():
                    break
                if now-self.pong >= VIEW_TIMEOUT:
                    self.timed_out = True
                    break
                b = self.voice.tick()
                self.send(type="tick",beacon=b,mode=("blackhole" if self.voice.mode=="mobile" else self.voice.mode),press=self.voice.id,
                          peak=self.voice.peak,count=self.voice.packets,
                          skydive=bool(self.skydive), mic=self.voice.mode, clicks=bool(self.click))
                self.voice.peak = 0
                await asyncio.sleep(.12)
        except Exception as exc:
            logging.error("Device/transport stopped: %s", type(exc).__name__)
        finally:
            self.end()

    async def close(self):
        self.end()
        self.voice.close()
        await self.video.close()


class SocketSession(Session):
    """Native H.264 path with bounded outstanding frames."""

    def __init__(self, screen, voice, ws):
        super().__init__(screen,voice)
        self.ws = ws
        self.outbox = asyncio.Queue(maxsize=16)
        self.sequence = self.acked = 0
        self.keysince = 0.0

    def send(self, **payload):
        if payload.get("type")=="tick" and not self.outbox.empty():
            # The next heartbeat will carry current state. A blocked TCP writer
            # must not accumulate a queue of stale ticks and evict the viewer.
            return
        if self.outbox.full():
            self.end()
        else:
            self.outbox.put_nowait(json.dumps(payload,separators=(",",":")))

    async def send_loop(self):
        while not self.finished.is_set():
            await self.ws.send_str(await self.outbox.get())

    async def frames(self):
        recovery = False
        while not self.finished.is_set():
            packet = await self.video.recv()
            if self.finished.is_set() or (self.lock_check and self.lock_check()):
                break
            # Bound in-flight frames on TCP. After skipping a predicted frame,
            # resume only at a fresh IDR, without replaying stale content.
            if self.sequence - self.acked >= 4:
                recovery = True
                continue
            if recovery and not packet.is_keyframe:
                if time.monotonic() - self.keysince > .18:
                    self.keysince = time.monotonic()
                    self.video.command("key")
                continue
            recovery = False
            self.sequence += 1
            header = struct.pack(">IIB",self.sequence,packet.pts & 0xffffffff,packet.is_keyframe)
            await self.ws.send_bytes(header + packet.payload)

    async def listen(self):
        async for msg in self.ws:
            if self.finished.is_set() or (self.lock_check and self.lock_check()):
                break
            if msg.type == web.WSMsgType.BINARY:
                self.voice.feed(msg.data)
            elif msg.type == web.WSMsgType.TEXT:
                if msg.data.startswith("ack:") and msg.data[4:].isascii() and msg.data[4:].isdigit():
                    seq = int(msg.data[4:])
                    if self.acked < seq <= self.sequence:
                        self.acked = seq
                else:
                    self.receive(msg.data)
            else:
                break

    async def stream(self):
        tasks = [asyncio.create_task(coro) for coro in
                 (self.listen(), self.frames(), self.send_loop(), self.monitor(), self.finished.wait())]
        try:
            done,_ = await asyncio.wait(tasks,return_when=asyncio.FIRST_COMPLETED)
            for t in done:
                t.result()
        finally:
            self.end()
            for t in tasks:
                t.cancel()
            await asyncio.gather(*tasks,return_exceptions=True)
            if self.lock_notice is not None:
                await close_locked(self.ws, self.lock_notice, self.tailnet_ip)
            elif self.timed_out:
                await self.ws.close(code=4002, message=b"Viewer heartbeat timeout")
            else:
                await self.ws.close()


async def close_locked(ws, tailnet, tailnet_ip=None):
    if ws.closed:
        return
    sharing = await asyncio.to_thread(mac_session.sharing_enabled)
    try:
        status = {"type":"locked","sharing":sharing,"tailnet":bool(tailnet)}
        if tailnet and sharing and tailnet_ip:
            status["tailnetIPv4"] = tailnet_ip
        await asyncio.wait_for(ws.send_json(status),1)
    except (ConnectionError, TimeoutError):
        pass
    finally:
        await ws.close(code=4001, message=b"Mac locked")


@web.middleware
async def headers(request, handler):
    response = await handler(request)
    response.headers.update({
        "Cache-Control":"no-store", "Referrer-Policy":"no-referrer",
        "Content-Security-Policy":"default-src 'self'; frame-ancestors 'none'; object-src 'none'; base-uri 'none'",
        "Permissions-Policy":"microphone=(self),camera=(),geolocation=()",
        "X-Content-Type-Options":"nosniff",
    })
    return response


class Host:
    def __init__(self, origin, options, lock_probe=mac_session.is_locked):
        self.origin, self.args = origin, options
        self.lock_probe = lock_probe
        self.lock_signal = False
        self.locked = True
        self.last_probe = 0.
        self.tailnet = bool(getattr(options, "tailnet", False))
        self.tailnet_ip = getattr(options,"tailnet_ip",None)
        self.auth = Auth(Devices(getattr(options,"state_dir",HOME)))
        self.session=self.device=None
        self.problem = None
        self.action_handler = None
        self.click_handler = None
        self.done=asyncio.Event()
        self.check_lock(force=True)

    def check_lock(self, force=False):
        now = time.monotonic()
        if not force and now-self.last_probe < .05:
            return self.locked
        self.last_probe = now
        self.locked = self.lock_signal or self.lock_probe()
        if self.locked:
            self.auth.token = ""
            if self.session and not self.session.finished.is_set():
                self.session.lock_notice = self.tailnet
                self.session.end()
        return self.locked

    def app(self):
        @web.middleware
        async def owner(request,handler):
            expected = getattr(self.args,"owner",None)
            if expected and request.headers.get("Tailscale-User-Login") != expected:
                raise web.HTTPForbidden()
            return await handler(request)
        app = web.Application(middlewares=[headers,owner],client_max_size=64*1024)
        async def health(request):
            return web.json_response({"app":"Skydive Mobile","version":1})
        app.router.add_get("/",health)
        app.router.add_get("/stream",self.socket)
        app.router.add_get("/desktop-status",self.socket)
        return app

    async def desktop_status(self, ws, pub, method):
        """Liveness for the paired login UI. No desktop traffic or passwords."""
        if (method!="resume" or not self.tailnet or not self.tailnet_ip
                or not self.check_lock(force=True) or not self.auth.devices.known(pub)
                or not await asyncio.to_thread(mac_session.sharing_enabled)
                or not self.check_lock(force=True)):
            await ws.close(code=1008)
            return ws
        try:
            seq=0
            layout=mac_session.display_layout(self.args.display)
            while not ws.closed and not self.done.is_set():
                if not self.auth.devices.known(pub) or (self.device and self.device!=pub):
                    break
                seq+=1
                status=dict(type="desktop",sequence=seq,tailnetIPv4=self.tailnet_ip,
                            locked=self.check_lock(force=True))
                if seq==1 and layout:
                    status["displays"]=layout
                await asyncio.wait_for(ws.send_json(status),2)
                msg=await ws.receive(timeout=4)
                if msg.type != web.WSMsgType.TEXT or msg.data != f"ack:{seq}":
                    break
                await asyncio.sleep(.8)
        except (TimeoutError, ConnectionError):
            pass
        finally:
            await ws.close(code=1008)
        return ws

    async def socket(self,request):
        if (request.headers.get("Origin")!=self.origin or
                request.host!=urllib.parse.urlsplit(self.origin).netloc or self.done.is_set()):
            raise web.HTTPForbidden()
        ws=web.WebSocketResponse(max_msg_size=2048,compress=False,timeout=1)
        await ws.prepare(request)
        self.check_lock(force=True)
        proof=await self.auth.verify(ws)
        if proof is None:
            await ws.close(code=1008)
            return ws
        pub,method=proof
        if request.path=="/desktop-status":
            return await self.desktop_status(ws,pub,method)
        if self.check_lock(force=True):
            if method != "resume" or not self.auth.devices.known(pub):
                await ws.close(code=1008)
                return ws
            await ws.send_json(dict(type="ready"))
            await close_locked(ws, self.tailnet, self.tailnet_ip)
            return ws
        if self.session or self.done.is_set():
            await ws.close(code=1013)
            return ws
        session=None
        try:
            # No await between rechecking the credential and reserving the host.
            self.problem=None
            session=SocketSession(Screen(self.args.display,self.args.width,self.args.mbps),
                                  Voice(self.args.audio),ws)
            self.auth.commit(pub,method)
            self.device=pub
            session.lock_check=self.check_lock
            session.tailnet_ip=self.tailnet_ip
            session.skydive=self.action_handler
            session.click=self.click_handler
            self.session=session
            await ws.send_json(dict(type="ready"))
            print("设备验证通过，已开始串流。",flush=True)
            self.check_lock(force=True)
            await session.stream()
            if session.timed_out:
                self.problem="手机连接超时。网络较慢时，在设置里选「1280 · 省流」后重启主机。"
        except Exception as exc:
            if not isinstance(exc, (ConnectionError, asyncio.CancelledError)):
                self.problem="未能传输画面或音频，请检查录屏权限、显示器及音频设备。"
            logging.error("Session stopped: %s",type(exc).__name__)
        finally:
            if session:
                try:
                    await session.close()
                finally:
                    self.session=None
                    self.device=None
            if not ws.closed:
                await ws.close(code=1011)
            if getattr(self.args,"once",False):
                self.done.set()
            else:
                print("本次串流已结束，Mac 等待已配对手机重连。",flush=True)
        return ws

    async def wait(self):
        while not self.done.is_set():
            self.check_lock(force=True)
            if self.session and self.device and not self.auth.devices.known(self.device):
                current=self.session
                current.end()
                await current.ws.close(code=1008)
            if getattr(self.args,"once",False) and not self.session and time.monotonic()>=self.auth.expires:
                break
            await asyncio.sleep(.15 if self.session else .4)

def tailscale_cli():
    # The macOS app dispatches to its CLI only with an absolute argv[0].
    return shutil.which("tailscale") or "tailscale"


async def tailscale(*args):
    p = await asyncio.create_subprocess_exec(tailscale_cli(),*args,stdout=asyncio.subprocess.PIPE)
    out,_ = await p.communicate()
    if p.returncode:
        raise RuntimeError("Tailscale 未连接")
    return json.loads(out)


async def start_proxy(port, localport):
    # The macOS CLI may be a shell wrapper. Own both it and the actual
    # foreground server, never the existing Tailscale daemon or other routes.
    return await asyncio.create_subprocess_exec(
        tailscale_cli(), "serve", f"--https={port}", f"http://127.0.0.1:{localport}",
        start_new_session=True, stdin=asyncio.subprocess.DEVNULL, stdout=asyncio.subprocess.DEVNULL)


async def stop_proxy(proxy):
    if os.name != "posix":
        if proxy.returncode is None:
            proxy.terminate()
        await proxy.wait()
        return
    # Wait for the child too. The wrapper can disappear before the child
    # releases its HTTPS listener, racing the next Start button press.
    try:
        os.killpg(proxy.pid, signal.SIGTERM)
        for _ in range(40):
            await asyncio.sleep(.025)
            os.killpg(proxy.pid, 0)
        os.killpg(proxy.pid, signal.SIGKILL)
    except ProcessLookupError:
        pass
    await proxy.wait()


def port_occupied(config, port):
    routes = [config, *(config.get("Foreground") or {}).values()]
    return any(str(port) in (route.get("TCP") or {}) for route in routes)


async def run(options, controller=None):
    if options.revoke_all:
        Devices(options.state_dir).revoke_all()
        print("已撤销所有已配对手机。")
        return
    options.state_dir.mkdir(mode=0o700,parents=True,exist_ok=True)
    if not CAPTURE.is_file():
        raise RuntimeError("请先运行 ./run.sh")
    if options.audio in ("blackhole","mobile"):
        import sounddevice
        output_device(sounddevice, MIC if options.audio == "mobile" else BH)
    options.owner = None
    ctx = None
    pin = ""
    address = "127.0.0.1"
    proxy = None
    port = options.port
    if options.tailnet:
        state = await tailscale("status","--json")
        domains = state.get("CertDomains")
        # Bind the separate desktop connection to this verified HTTPS peer.
        options.tailnet_ip=next((ip for ip in state.get("Self",{}).get("TailscaleIPs",[])
                                 if ip.startswith("100.") and ":" not in ip),None)
        if not domains or state["BackendState"] != "Running":
            raise RuntimeError("请先连接 Tailscale 并启用 HTTPS。")
        if port_occupied(await tailscale("serve","status","--json"), port):
            raise RuntimeError(f"Tailscale 的 {port} 端口正在使用。请确认没有重复启动主机。")
        options.owner = state["User"][str(state["Self"]["UserID"])]["LoginName"]
        if not options.owner:
            raise RuntimeError("无法验证 Tailscale 设备所有者")
        origin = f"https://{domains[0]}:{port}"
    elif options.lan:
        from lan import select_address, server_identity
        address = select_address(options.lan)
        ctx, pin = server_identity(address,options.state_dir)
        origin = f"https://{address}:{port}"
    elif options.hostname:
        ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        ctx.load_cert_chain(options.cert,options.key)
        address = options.bind
        origin = f"https://{options.hostname}:{port}"
    else:
        origin = f"http://127.0.0.1:{port}"

    host = Host(origin,options)
    if options.standby or controller:
        host.auth.token=""
    runner = web.AppRunner(host.app(),access_log=None,shutdown_timeout=2)
    await runner.setup()
    loop = asyncio.get_running_loop()
    for signum in (signal.SIGINT,signal.SIGTERM,signal.SIGHUP):
        loop.add_signal_handler(signum,host.done.set)
    try:
        site = web.TCPSite(runner,address,0 if options.tailnet else port,ssl_context=ctx)
        await site.start()
        if options.tailnet:
            localport = runner.addresses[0][1]
            proxy = await start_proxy(port, localport)
            await asyncio.sleep(1)
            if proxy.returncode is not None:
                raise RuntimeError("临时 Tailscale HTTPS 服务启动失败")
        if controller:
            await controller(host, pin, proxy)
            return
        url = origin+"/#"+host.auth.token+("."+pin if pin else "")
        print("Skydive Mobile · 新设备扫码一次，5 分钟内有效。已配对手机可直接重连。")
        print("音频模式",options.audio," · 退出前请在 Mac 单独停止 Skydive 的监听。")
        if not options.tailnet and not ctx:
            print("当前只监听回环地址。Android USB 使用 adb reverse。")
        if host.locked:
            print("Mac 已锁定，仅允许已配对设备查询状态。解锁后重启命令行主机即可添加新手机。",flush=True)
        elif options.standby:
            print("仅允许已配对手机重连。",flush=True)
        elif sys.stdout.isatty():
            qr = qrcode.QRCode(border=2)
            qr.add_data(url)
            qr.make()
            qr.print_ascii(invert=True)
            print(url,flush=True)
        elif options.pair_file:
            with os.fdopen(os.open(options.pair_file,os.O_WRONLY|os.O_CREAT|os.O_EXCL,0o600),"w") as f:
                f.write(url)
        else:
            raise RuntimeError("请在交互终端启动，配对凭据不会写入日志")
        await host.wait()
    finally:
        host.done.set()
        if host.session:
            host.session.end()
        if proxy:
            await stop_proxy(proxy)
        await runner.cleanup()
        print("主机已退出。")


def parse():
    p = argparse.ArgumentParser(description="Skydive Mobile 手机预览与按住说话")
    p.add_argument("--audio",choices=("off","meter","blackhole","mobile"),default="meter")
    p.add_argument("--display",default="main")
    p.add_argument("--width",type=int,choices=(1280,1600,1920,2560,3024),default=1920)
    p.add_argument("--mbps",type=int,default=12)
    p.add_argument("--port",type=int,default=8443)
    p.add_argument("--pair-file",type=Path)
    p.add_argument("--state-dir",type=Path,default=HOME)
    p.add_argument("--revoke-all",action="store_true")
    p.add_argument("--once",action="store_true",help="断开后退出主机")
    p.add_argument("--standby",action="store_true",help="禁用新设备注册，仅接受已配对手机")
    group=p.add_mutually_exclusive_group()
    group.add_argument("--tailnet",action="store_true")
    group.add_argument("--usb",action="store_true",help="仅监听本机回环地址，适合 ADB USB 调试")
    group.add_argument("--hostname")
    group.add_argument("--lan",nargs="?",const="auto",metavar="IP",
                       help="仅绑定本机局域网 IPv4，二维码包含临时证书指纹")
    p.add_argument("--bind",default="127.0.0.1")
    p.add_argument("--cert")
    p.add_argument("--key")
    args=p.parse_args()
    if not (args.usb or args.hostname or args.lan or args.pair_file):
        args.tailnet=True
    if args.hostname and not (args.cert and args.key):
        p.error("请提供 --cert 和 --key")
    if args.port<1024 or args.port>65535:
        p.error("使用独立的非特权端口")
    return args


if __name__=="__main__":
    try:
        asyncio.run(run(parse()))
    except (RuntimeError,OSError) as exc:
        sys.exit(str(exc))
