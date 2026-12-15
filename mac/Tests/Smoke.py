"""Check the frozen transport in isolation. No live desktop or speaker access."""
import asyncio
import json
import os
from pathlib import Path
import sys
from urllib.parse import urlsplit

async def check():
    binary = Path(sys.argv[1])/"Contents/Helpers/RelayHost.app/Contents/MacOS/RelayHost"
    state = binary.parents[7]/"smoke-state"
    p = await asyncio.create_subprocess_exec(str(binary),"--usb","--port","18779",
        "--state-dir",str(state),"--audio","meter",env={"HOME":str(Path.home()),
        "PATH":"/usr/bin:/bin:/usr/sbin:/sbin"},cwd="/",
        stdin=asyncio.subprocess.PIPE,stdout=asyncio.subprocess.PIPE)
    async def event(kind):
        while True:
            line = await asyncio.wait_for(p.stdout.readline(), 12)
            assert line, f"helper closed before {kind}"
            if not line.startswith(b"{"):
                continue
            msg = json.loads(line)
            assert msg["event"] != "failure", msg.get("error","startup failed")
            if msg["event"]==kind:
                return msg
    try:
        await event("ready")
        assert (await event("status"))["devices"]==[]
        p.stdin.write(b"pair\n")
        url=urlsplit((await event("pair"))["link"])
        assert url.hostname=="127.0.0.1" and len(url.fragment)==32
        p.stdin.write(b"cancel\npair\n")
        url2=urlsplit((await event("pair"))["link"])
        assert url2.fragment!=url.fragment
        p.stdin.close()
        await asyncio.wait_for(p.wait(),8)
        assert p.returncode==0
        print("PASS frozen service, pairing rotation, parent pipe shutdown")
    finally:
        if p.returncode is None:
            p.terminate()
            await p.wait()

asyncio.run(check())
