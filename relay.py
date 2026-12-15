"""One foreground session, one short-lived pairing credential, no public relay."""
import argparse
import asyncio
import contextlib
import hmac
import json
import logging
from pathlib import Path
import secrets
import signal
import ssl
import sys
import struct
import time
import urllib.parse

from aiohttp import web
from aiortc import RTCPeerConnection, RTCConfiguration, RTCSessionDescription, RTCRtpSender
import qrcode

from media import ROOT, Screen, Voice


class Session:
    def __init__(self, screen, voice):
        self.pc = RTCPeerConnection(RTCConfiguration(iceServers=[]))
        self.video, self.voice = screen, voice
        self.control = None
        self.finished = asyncio.Event()
        self.watchdog = None
        self.last_crop = 0.
        self.started = self.pong = time.monotonic()
        self.pc.on("datachannel", self.channel)
        self.pc.on("connectionstatechange", self.state)
        self.video.on("ended", self.end)

    def state(self):
        if not isinstance(self,SocketSession):
            print("WebRTC",self.pc.connectionState,flush=True)
        if self.pc.connectionState in ("failed", "closed", "disconnected"):
            self.end()

    def end(self):
        self.voice.mute()
        self.finished.set()

    def channel(self, channel):
        channel.on("close", self.end)
        if channel.label == "control" and self.control is None:
            self.control = channel
            channel.on("message", self.receive)
        elif channel.label == "mic" and not channel.ordered and channel.maxRetransmits == 0:
            channel.on("message", self.voice.feed)
        else:
            self.end()

    def send(self, **payload):
        if self.control and self.control.readyState == "open" and self.control.bufferedAmount < 8192:
            self.control.send(json.dumps(payload,separators=(",",":")))

    def receive(self, raw):
        if not isinstance(raw,str) or len(raw)>256 or self.finished.is_set():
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
        elif kind == "pong" and self.voice.fresh(beacon):
            self.pong = time.monotonic()
            self.voice.keep(press,beacon)
        elif kind == "down":
            accepted = self.voice.begin(press,beacon)
            self.send(type="gate",press=self.voice.id if accepted else 0,denied=0 if accepted else press)
        elif kind == "up" and press == self.voice.id:
            self.voice.mute()
            self.send(type="gate",press=0)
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
                # Disconnect on lost browser heartbeat, even if ICE stays connected.
                if now-self.pong > (2 if self.control or isinstance(self,SocketSession) else 15):
                    break
                b = self.voice.tick()
                self.send(type="tick",beacon=b,mode=self.voice.mode,press=self.voice.id,
                          peak=self.voice.peak,count=self.voice.packets)
                self.voice.peak = 0
                await asyncio.sleep(.12)
        except Exception as exc:
            logging.error("Device/transport stopped: %s", type(exc).__name__)
        finally:
            self.end()

    async def answer(self,sdp):
        tc = self.pc.addTransceiver("video", direction="sendonly")
        tc.setCodecPreferences([c for c in RTCRtpSender.getCapabilities("video").codecs
                                if c.mimeType.lower() in ("video/h264","video/rtx")])
        # Avoid ending ICE when mDNS cannot resolve across the private network.
        sdp = sdp.replace("a=end-of-candidates\r\n","")
        await self.pc.setRemoteDescription(RTCSessionDescription(sdp=sdp,type="offer"))
        if len(self.pc.getTransceivers()) != 1:
            raise ValueError("single video transceiver required")
        tc.sender.replaceTrack(self.video)
        answer = await self.pc.createAnswer()
        if "H264/90000" not in answer.sdp:
            raise ValueError("H264 required")
        await self.pc.setLocalDescription(answer)
        self.watchdog = asyncio.create_task(self.monitor())
        return self.pc.localDescription.sdp

    async def close(self):
        self.end()
        if self.watchdog:
            self.watchdog.cancel()
            with contextlib.suppress(asyncio.CancelledError):
                await self.watchdog
        self.voice.close()
        await self.video.close()
        await self.pc.close()


class SocketSession(Session):
    """WebCodecs path for networks that cannot establish a WebRTC UDP pair."""

    def __init__(self, screen, voice, ws):
        super().__init__(screen,voice)
        self.ws = ws
        self.outbox = asyncio.Queue(maxsize=16)
        self.sequence = self.acked = 0
        self.keysince = 0.0

    def send(self, **payload):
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
            await self.ws.send_bytes(header + bytes(packet))

    async def listen(self):
        async for msg in self.ws:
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
            await self.ws.close()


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
    def __init__(self, origin, options):
        self.origin, self.args = origin, options
        self.key = secrets.token_urlsafe(24)
        self.expires = time.monotonic()+300
        self.claimed = False
        self.done = asyncio.Event()
        self.session = None

    def app(self):
        @web.middleware
        async def owner(request,handler):
            expected = getattr(self.args,"owner",None)
            if expected and request.headers.get("Tailscale-User-Login") != expected:
                raise web.HTTPForbidden()
            return await handler(request)
        app = web.Application(middlewares=[headers,owner],client_max_size=64*1024)
        async def health(request):
            return web.json_response({"app":"DiveRelay","version":1})
        app.router.add_get("/",health)
        app.router.add_get("/stream",self.socket)
        app.router.add_post("/pair",self.pair)
        return app

    async def socket(self, request):
        if (request.headers.get("Origin")!=self.origin or
                request.host != urllib.parse.urlsplit(self.origin).netloc or self.claimed):
            raise web.HTTPForbidden()
        ws = web.WebSocketResponse(max_msg_size=2048,compress=False,timeout=1)
        await ws.prepare(request)
        try:
            first = await ws.receive(timeout=4)
        except TimeoutError:
            await ws.close()
            return ws
        if (first.type!=web.WSMsgType.TEXT or self.claimed or time.monotonic()>=self.expires
                or not hmac.compare_digest(first.data.encode(),self.key.encode())):
            await ws.close(code=1008)
            return ws
        self.claimed = True
        try:
            screen = Screen(self.args.display,self.args.width,self.args.mbps)
            self.session = SocketSession(screen,Voice(self.args.audio),ws)
            print("WebCodecs 已配对。按 Ctrl+C 随时结束串流。",flush=True)
            await self.session.stream()
        except Exception as exc:
            logging.error("WebCodecs stopped: %s",type(exc).__name__)
        finally:
            self.done.set()
        return ws

    async def pair(self, request):
        auth = request.headers.get("Authorization","").encode()
        if (request.headers.get("Origin")!=self.origin or
            request.host != urllib.parse.urlsplit(self.origin).netloc or
            not hmac.compare_digest(auth, ("Bearer "+self.key).encode()) or
            time.monotonic()>=self.expires or self.claimed):
            raise web.HTTPForbidden()
        self.claimed = True
        try:
            sdp = await asyncio.wait_for(request.text(),5)
            voice = Voice(self.args.audio)
            self.session = Session(Screen(self.args.display,self.args.width,self.args.mbps),voice)
            sdp = await asyncio.wait_for(self.session.answer(sdp),12)
            print("已配对。按 Ctrl+C 随时结束串流。",flush=True)
            return web.Response(text=sdp,content_type="application/sdp")
        except Exception as error:
            self.done.set()
            logging.error("Pairing failed: %s",type(error).__name__)
            raise web.HTTPBadRequest() from None

    async def wait(self):
        while not self.done.is_set():
            if self.session and self.session.finished.is_set():
                break
            if not self.claimed and time.monotonic()>=self.expires:
                break
            await asyncio.sleep(.1)

async def tailscale(*args):
    p = await asyncio.create_subprocess_exec("tailscale",*args,stdout=asyncio.subprocess.PIPE)
    out,_ = await p.communicate()
    if p.returncode:
        raise RuntimeError("Tailscale 未连接")
    return json.loads(out)


async def run(options):
    if not (ROOT/".build/capture").is_file():
        raise RuntimeError("请先运行 ./run.sh")
    if options.audio == "blackhole":
        import sounddevice
        from media import blackhole
        blackhole(sounddevice)
    options.owner = None
    ctx = None
    address = "127.0.0.1"
    proxy = None
    port = options.port
    if options.tailnet:
        state = await tailscale("status","--json")
        domains = state.get("CertDomains")
        occupied = (await tailscale("serve","status","--json")).get("TCP") or {}
        if not domains or state["BackendState"]!="Running" or str(port) in occupied:
            raise RuntimeError("需要可用的 Tailscale HTTPS 和空闲端口")
        options.owner = state["User"][str(state["Self"]["UserID"])]["LoginName"]
        if not options.owner:
            raise RuntimeError("无法验证 Tailscale 设备所有者")
        origin = f"https://{domains[0]}:{port}"
    elif options.hostname:
        ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        ctx.load_cert_chain(options.cert,options.key)
        address = options.bind
        origin = f"https://{options.hostname}:{port}"
    else:
        origin = f"http://127.0.0.1:{port}"

    host = Host(origin,options)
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
            proxy = await asyncio.create_subprocess_exec(
                "tailscale","serve",f"--https={port}",f"http://127.0.0.1:{localport}",
                stdin=asyncio.subprocess.DEVNULL,stdout=asyncio.subprocess.DEVNULL)
            await asyncio.sleep(1)
            if proxy.returncode is not None:
                raise RuntimeError("临时 Tailscale HTTPS 服务启动失败")
        url = origin+"/#"+host.key
        print("DiveRelay · 五分钟内有效，仅限一次连接。请不要分享配对链接。")
        print("音频模式",options.audio," · 退出前请在 Mac 单独停止 Skydive 的监听。")
        if not options.tailnet and not ctx:
            print("当前为 Mac 本机测试模式，手机请改用 --tailnet 或指定 HTTPS 证书。")
        if sys.stdout.isatty():
            qr = qrcode.QRCode(border=2)
            qr.add_data(url)
            qr.make()
            qr.print_ascii(invert=True)
            print(url,flush=True)
        elif options.pair_file:
            import os
            with os.fdopen(os.open(options.pair_file,os.O_WRONLY|os.O_CREAT|os.O_EXCL,0o600),"w") as f:
                f.write(url)
        else:
            raise RuntimeError("请在交互终端启动，配对凭据不会写入日志")
        await host.wait()
    finally:
        if host.session:
            host.session.end()
        if proxy and proxy.returncode is None:
            proxy.terminate()
            await proxy.wait()
        await runner.cleanup()
        if host.session:
            await host.session.close()
        print("串流已结束。")


def parse():
    p = argparse.ArgumentParser(description="DiveRelay 手机预览与按住说话")
    p.add_argument("--audio",choices=("off","meter","blackhole"),default="meter")
    p.add_argument("--display",default="main")
    p.add_argument("--width",type=int,choices=(1280,1600,1920,2560,3024),default=1920)
    p.add_argument("--mbps",type=int,default=12)
    p.add_argument("--port",type=int,default=8443)
    p.add_argument("--pair-file",type=Path)
    group=p.add_mutually_exclusive_group()
    group.add_argument("--tailnet",action="store_true")
    group.add_argument("--hostname")
    p.add_argument("--bind",default="127.0.0.1")
    p.add_argument("--cert")
    p.add_argument("--key")
    args=p.parse_args()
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
