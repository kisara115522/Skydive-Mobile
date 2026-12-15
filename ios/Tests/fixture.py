"""Local integration test fixture. No display capture, microphone or persistent credentials."""

import asyncio
import pathlib
import re
import subprocess
import sys
from fractions import Fraction

import av
from aiohttp import web

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[2]))
from relay import SocketSession
from media import Screen, Voice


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
        p = av.Packet(self.nals)
        p.pts = self.frames * 3000
        p.time_base = Fraction(1, 90000)
        p.is_keyframe = True
        self.frames += 1
        return p


async def socket(request):
    if request.headers.get("Origin") != "http://127.0.0.1:18861":
        raise web.HTTPForbidden()
    ws = web.WebSocketResponse(max_msg_size=2048, compress=False)
    await ws.prepare(request)
    if (await ws.receive(timeout=4)).data != "x" * 32:
        await ws.close()
        return ws
    session = SocketSession(Synthetic(), Voice("meter"), ws)
    try:
        await session.stream()
    finally:
        print("acknowledged", session.acked, "audio packets", session.voice.packets,
              "view", session.video.rect, flush=True)
        await session.close()
    return ws


async def health(_):
    return web.Response(text="diverelay-test")


if __name__ == "__main__":
    app = web.Application()
    app.router.add_get("/fixture", health)
    app.router.add_get("/stream", socket)
    web.run_app(app, host="127.0.0.1", port=18861, access_log=None)
