"""Local transport endpoints. Never open a default audio device."""
import asyncio
import fractions
import logging
import math
from pathlib import Path
import struct
import threading
import time

import av
from aiortc import MediaStreamTrack
from aiortc.mediastreams import MediaStreamError

ROOT = Path(__file__).resolve().parent
HZ = 48_000
FRAME = 480  # 10 ms of mono, signed little-endian PCM
AUDIO = struct.Struct("!III")  # press, sequence, last server beacon
VIDEO = struct.Struct("!IQB")  # payload length, mach uptime ns, IDR flag
BH = "BlackHole 2ch"


class Screen(MediaStreamTrack):
    kind = "video"

    def __init__(self, display, width, bitrate):
        super().__init__()
        self.args = [str(ROOT / ".build/capture"), str(display), str(width), str(bitrate)]
        self.process = None
        self.first_ns = None
        self.last_key = 0.0
        self.frames = 0
        self.rect = (0.5, 0.5, 1.0)
        self.lock = asyncio.Lock()

    async def recv(self):
        async with self.lock:
            if self.readyState != "live":
                raise MediaStreamError
            if not self.process:
                self.process = await asyncio.create_subprocess_exec(
                    *self.args, stdin=asyncio.subprocess.PIPE, stdout=asyncio.subprocess.PIPE)
                self.command(" ".join(map(str, self.rect)))
            reader = self.process.stdout
        try:
            header = await asyncio.wait_for(reader.readexactly(VIDEO.size), 6)
            length, ns, key = VIDEO.unpack(header)
            if not 0 < length < 12_000_000:
                raise ValueError("invalid capture frame")
            data = await asyncio.wait_for(reader.readexactly(length), 2)
        except (ValueError, asyncio.IncompleteReadError, TimeoutError):
            logging.error("Screen stream ended")
            self.stop()
            raise MediaStreamError
        if self.first_ns is None:
            self.first_ns = ns
        if key:
            self.last_key = time.monotonic()
        packet = av.Packet(data)
        packet.pts = packet.dts = (ns-self.first_ns)*90_000//1_000_000_000
        packet.time_base = fractions.Fraction(1, 90_000)
        packet.is_keyframe = bool(key)
        self.frames += 1
        return packet

    def command(self, line):
        if self.process and self.process.returncode is None and not self.process.stdin.is_closing():
            self.process.stdin.write((line+"\n").encode())

    def crop(self, x, y, zoom):
        if not all(type(v) in (int, float) and -10 < v < 10 and math.isfinite(v)
                   for v in (x, y, zoom)):
            return
        zoom = min(4, max(1, zoom))
        h = 0.5/zoom
        clamp = lambda c: min(1-h, max(h, c))
        self.rect = (clamp(x), clamp(y), zoom)
        self.command(" ".join(map(str,self.rect)))

    async def close(self):
        self.stop()
        async with self.lock:
            p = self.process
            if p and p.returncode is None:
                p.stdin.close()
                try:
                    await asyncio.wait_for(p.wait(), 1.2)
                except TimeoutError:
                    if p.returncode is None:
                        p.kill()
                    await p.wait()


def blackhole(sd):
    hits = [i for i, d in enumerate(sd.query_devices())
            if d["name"] == BH and d["max_output_channels"] == d["max_input_channels"] == 2
            and sd.query_hostapis(d["hostapi"])["name"] == "Core Audio"]
    if len(hits) != 1:
        raise RuntimeError("需要 BlackHole 2ch。未选择任何替代设备。")
    if sd.default.device[1] == hits[0]:
        raise RuntimeError("请先把系统输出从 BlackHole 改回扬声器或耳机，避免声音回流。")
    return hits[0]


class Voice:
    """Drop on congestion, stale lease, duplicate sequence, or late packet after release."""

    def __init__(self, mode, clock=time.monotonic):
        self.clock, self.mode = clock, mode
        self.stream = None
        self.lock = threading.Lock()
        self.play = bytearray()
        self.beacons = {}
        self.id = 0
        self.highest_press = 0
        self.packets = 0
        self.peak = 0
        self.beacon = 0
        self.last_seq = -1
        self.deadline = 0.0
        self.last_audio = 0.0
        if mode == "blackhole":
            import sounddevice as sd
            device = blackhole(sd)
            self.stream = sd.RawOutputStream(
                samplerate=HZ, blocksize=FRAME, channels=2, device=device, dtype="int16",
                callback=self.render, latency="low")
            self.stream.start()

    def tick(self):
        now = self.clock()
        self.beacon += 1
        self.beacons = {k:v for k,v in self.beacons.items() if now-v < .35}
        self.beacons[self.beacon] = now
        if self.id and now >= self.deadline:
            self.mute()
        if self.stream is not None and not self.stream.active:
            self.mute()
            raise RuntimeError("音频设备已离线")
        return self.beacon

    def fresh(self, beacon):
        return type(beacon) is int and self.clock()-self.beacons.get(beacon, -10) < .35

    def begin(self, press, beacon):
        if self.mode == "off" or type(press) is not int or not self.highest_press < press <= 0xffffffff:
            return False
        if self.id or not self.fresh(beacon):
            return False
        self.last_seq = -1
        self.id = self.highest_press = press
        self.deadline = self.clock() + .45
        return True

    def keep(self, press, beacon):
        if self.id == press and self.fresh(beacon) and self.clock() < self.deadline:
            self.deadline = self.clock() + .45

    def feed(self, packet):
        if not isinstance(packet,bytes) or len(packet) != AUDIO.size + FRAME*2:
            return False
        press, seq, beacon = AUDIO.unpack_from(packet)
        now = self.clock()
        if (not self.id or press != self.id or seq <= self.last_seq
                or now >= self.deadline or not self.fresh(beacon)):
            return False
        self.last_seq = seq
        self.packets += 1
        mono = memoryview(packet)[AUDIO.size:].cast("h")
        self.peak = max(self.peak, max(mono), -min(mono))
        self.last_audio = now
        if self.stream is not None:
            stereo = bytearray(FRAME*4)
            channels = memoryview(stereo).cast("h")
            channels[0::2] = mono
            channels[1::2] = mono
            with self.lock:
                # At most 30 ms in front of the hardware callback.
                self.play.extend(stereo)
                del self.play[:-FRAME*4*3]
        return True

    def render(self, dst, frames, timing, status):
        dst[:] = bytes(len(dst))
        if not self.lock.acquire(False):
            return
        try:
            now = self.clock()
            if not self.id or now >= self.deadline or now-self.last_audio > .075:
                self.play.clear()
                return
            n = min(len(dst),len(self.play))
            dst[:n] = bytes(self.play[:n])
            del self.play[:n]
        finally:
            self.lock.release()

    def mute(self):
        self.id = 0
        self.peak = 0
        with self.lock:
            self.play.clear()

    def close(self):
        self.mute()
        if self.stream is not None:
            self.stream.abort()
            self.stream.close()
            self.stream = None
