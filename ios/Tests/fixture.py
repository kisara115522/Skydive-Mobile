"""Local integration test fixture. No display capture, microphone or persistent credentials."""

import asyncio
import json
import struct
import pathlib
import re
import subprocess
import sys
import ssl
from aiohttp import web

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[2]))
from relay import SocketSession
from media import Packet, Screen, Voice
from lan import server_identity
from pairing import Auth


class Synthetic(Screen):
    def __init__(self):
        super().__init__("unused", 640, 1)
        # Use a static synthetic frame. Convert alternate 3-byte separator form
        # to the Mac host's 4-byte Annex B convention.
        frame = subprocess.check_output([
            "ffmpeg", "-loglevel", "error", "-f", "lavfi", "-i", "testsrc2=size=640x360",
            "-frames:v", "1", "-c:v", "libx264", "-profile:v", "baseline", "-f", "h264", "-"
        ])
        self.nals = b"".join(b"\x00\x00\x00\x01" + n for n in re.split(b"\x00\x00\x00?\x01", frame) if n)

    async def recv(self):
        await asyncio.sleep(1/30)
        p = Packet(self.nals, self.frames * 3000, True)
        self.frames += 1
        return p


class TestSession(SocketSession):
    """Never delegate Skydive requests to the Mac desktop helper."""

    def send(self, **payload):
        if payload.get("type") == "tick":
            payload["skydive"] = True
        super().send(**payload)

    def receive(self, raw):
        message = json.loads(raw)
        if message.get("type") != "skydive":
            super().receive(raw)
            return
        action = message.get("action")
        if action not in {"open", "listen", "end", "shortcut"} or not self.voice.fresh(message.get("beacon")):
            self.send(type="skydive", action=action, ok=False, message="stale")
            return
        print("simulated:", action, flush=True)
        self.send(type="skydive", action=action, ok=action != "listen", message="mock " + action)


class VolatileDevices:
    def __init__(self):
        self.keys = set()

    def known(self, key):
        return key in self.keys

    def remember(self, key):
        self.keys.add(key)


devices = VolatileDevices()


class TestAuth(Auth):
    """Loopback-only scenarios selected by distinct synthetic enrollment codes."""
    scenario = "x"

    def allowed(self, hello, pub):
        for mode in ("L", "D", "C", "A", "R"):
            if hello.get("token") == mode * 32:
                self.token = mode * 32
                self.scenario = mode
                break
        return super().allowed(hello, pub)


async def simulate_lock(ws, scenario):
    if scenario == "A":
        # Synthetic transition after starting a stream, with no system lock.
        screen = Synthetic()
        for seq in range(1, 6):
            packet = await screen.recv()
            await ws.send_bytes(struct.pack(">IIB", seq, packet.pts, 1) + packet.payload)
            await ws.send_json(dict(type="tick", mode="meter", beacon=seq, press=0, peak=0))
            if not (await ws.receive_str(timeout=2)).startswith("ack:"):
                raise ValueError("Missing ACK")
            await ws.receive_json(timeout=2)
        await screen.close()
    if scenario != "C":
        await ws.send_json(dict(type="locked", sharing=scenario != "D", tailnet=True,
                                url="screens://never-use.invalid", host="never-use.invalid"))
    await ws.close(code=4001)


async def socket(request):
    if request.headers.get("Origin") != "http://127.0.0.1:18861":
        raise web.HTTPForbidden()
    ws = web.WebSocketResponse(max_msg_size=2048, compress=False)
    await ws.prepare(request)
    auth = TestAuth(devices)
    auth.token = "x" * 32  # A fresh test-only enrollment for each connection.
    accepted = await auth.verify(ws)
    if not accepted:
        await ws.close(code=1008)
        return ws
    auth.commit(*accepted)
    print("verified", accepted[1], flush=True)
    await ws.send_json({"type": "ready"})
    if auth.scenario not in ("x","R"):
        await simulate_lock(ws, auth.scenario)
        return ws
    session = TestSession(Synthetic(), Voice("meter"), ws)
    if auth.scenario == "R":
        # Interrupt only initial enrollment. A manual resume uses normal playback.
        asyncio.get_running_loop().call_later(1.6,session.end)
    try:
        await session.stream()
    except ConnectionResetError:
        # The simulator may close while a synthetic frame is being written.
        if not (ws.closed or ws.exception() or session.acked):
            raise
    finally:
        print("acknowledged", session.acked, "audio packets", session.voice.packets,
              "view", session.video.rect, flush=True)
        await session.close()
    return ws


async def certificate(_):
    # Retrieve only the public leaf from the real Mac identity over loopback.
    # XCTest checks the DER digest against the Mac pin and verifies Apple trust.
    context, pin = server_identity("192.168.7.21")
    server = await asyncio.start_server(lambda _, w: w.close(), "127.0.0.1", 0, ssl=context)
    async with server:
        address = server.sockets[0].getsockname()
        pem = await asyncio.to_thread(ssl.get_server_certificate, address, timeout=2)
    return web.Response(body=ssl.PEM_cert_to_DER_cert(pem), headers={"X-Leaf-Digest": pin})


async def health(_):
    return web.Response(text="diverelay-test")


if __name__ == "__main__":
    app = web.Application()
    app.router.add_get("/fixture", health)
    app.router.add_get("/certificate", certificate)
    app.router.add_get("/stream", socket)
    web.run_app(app, host="127.0.0.1", port=18861, access_log=None)
