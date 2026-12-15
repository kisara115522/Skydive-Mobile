"""Private stdio bridge for the native menu bar app. No additional listening port."""
import asyncio
import json
import secrets
import os
import sys
import time

import relay
from media import CAPTURE


def emit(event, **fields):
    print(json.dumps({"event":event, **fields}, separators=(",",":")), flush=True)


def report(host):
    devices = host.auth.devices
    current = host.session
    fp = devices.fingerprint(host.device) if host.device else ""
    return dict(devices=devices.list_ids(), active=fp, error=host.problem or "", locked=host.locked,
                speaking=bool(current and current.voice.id),
                streaming=bool(current and current.video.frames))


class Actions:
    def __init__(self):
        self.pending=None

    def request(self,session,action):
        if self.pending and self.pending[0] is session:
            session.send(type="skydive",action=action,ok=False,message="请等待上一个操作完成。")
            return
        token=secrets.token_hex(12)
        self.pending=(session,action,token)
        emit("skydive",action=action,request=token)
        asyncio.get_running_loop().call_later(7,self.finish,token,False,"未收到 Mac 确认，请查看画面。")

    def finish(self,token,ok,message):
        if not self.pending or self.pending[2]!=token:
            return
        session,action,_=self.pending
        self.pending=None
        if not session.finished.is_set():
            session.send(type="skydive",action=action,ok=ok,message=message[:120])


def enable_pointer(host, enabled):
    def pointer(action, x, y):
        if not host.device:
            return
        # The native host must still lift a held button on lock or revocation.
        if action != "cancel" and (host.check_lock(force=True)
                                   or not host.auth.devices.known(host.device)):
            return
        emit("pointer", action=action, device=host.auth.devices.fingerprint(host.device),
             x=x, y=y, timestamp=time.time())

    if host.session:
        host.session.cancel_drag()
    host.pointer_handler = pointer if enabled else None
    host.click_handler = (lambda x, y: pointer("click", x, y)) if enabled else None
    if host.session:
        host.session.pointer = host.pointer_handler
        host.session.click = host.click_handler


async def commands(host, pin, actions):
    # This private pipe closes automatically if the app crashes or quits.
    reader = asyncio.StreamReader(limit=1024)
    transport, _ = await asyncio.get_running_loop().connect_read_pipe(
        lambda: asyncio.StreamReaderProtocol(reader),sys.stdin.buffer)
    try:
        while not host.done.is_set():
            line = await reader.readline()
            if not line:
                break
            command = line.decode("utf8",errors="replace").strip()
            if command.startswith("{"):
                answer = json.loads(command)
                actions.finish(answer.get("request"),answer.get("ok") is True,answer.get("message",""))
                continue
            if command == "stop":
                break
            if command in ("clicks-on", "clicks-off"):
                enable_pointer(host, command == "clicks-on")
            elif command in ("screen-lock", "screen-unlock"):
                host.lock_signal = command == "screen-lock"
                host.check_lock(force=True)
                continue
            if command == "pair" and not host.session and not host.check_lock(force=True):
                host.auth.renew()
                suffix = "." + pin if pin else ""
                emit("pair", link=host.origin+"/#"+host.auth.token+suffix)
            elif command == "cancel":
                host.auth.token=""
            elif command.startswith("revoke "):
                if host.device and host.auth.devices.fingerprint(host.device) == command[7:]:
                    host.session.cancel_drag()
                host.auth.devices.revoke(command[7:])
            elif command == "revoke-all":
                if host.session:
                    host.session.cancel_drag()
                host.auth.devices.revoke_all()
                host.auth.token=""
    finally:
        transport.close()
        host.done.set()


async def supervise(host, pin, proxy):
    last=None
    previous=False
    actions=Actions()
    host.action_handler=actions.request
    emit("ready", endpoint=host.origin, locked=host.check_lock(force=True))
    task=asyncio.create_task(commands(host,pin,actions))
    monitor=asyncio.create_task(host.wait())
    try:
        while not host.done.is_set():
            if proxy and proxy.returncode is not None:
                raise RuntimeError("Tailscale 已退出，请检查连接后重新启动。")
            if monitor.done():
                monitor.result()
                break
            if host.auth.token and time.monotonic() >= host.auth.expires:
                host.auth.token=""
            if previous and not host.auth.token:
                emit("expired")
            previous=bool(host.auth.token)
            snapshot=report(host)
            if snapshot != last:
                emit("status",**snapshot)
                last=snapshot
            await asyncio.sleep(.15)
    finally:
        host.done.set()
        for worker in (task,monitor):
            worker.cancel()
        await asyncio.gather(task,monitor,return_exceptions=True)


def main():
    os.umask(0o077)
    if sys.argv[1:]==["--self-check"]:
        import sounddevice as sd
        import lan
        assert CAPTURE.is_file()
        assert len(lan.server_identity("192.168.1.10")[1])==64
        emit("ok", audio=sd.get_portaudio_version()[0])
        return
    options=relay.parse()
    if sys.stdin.isatty() or sys.stdout.isatty():
        raise RuntimeError("Launch the menu app instead.")
    asyncio.run(relay.run(options,supervise))


if __name__=="__main__":
    try:
        main()
    except BrokenPipeError:
        pass
    except Exception as exc:
        message = "麦克风设备不可用，请切换到测音模式。" if "PortAudio" in type(exc).__name__ else "无法启动，请检查网络、端口和系统权限。"
        if isinstance(exc, RuntimeError):
            message=str(exc)
        if isinstance(exc, OSError):
            message="无法监听端口或访问配对数据。请检查是否已启动了另一个主机。"
        emit("failure",error=message,action=getattr(exc,"action",""))
        sys.exit(1)
