"""Check the frozen transport in isolation. No live desktop or speaker access."""
import asyncio
import base64
import json
import sqlite3
import aiohttp
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import ec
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
        initial=await event("ready")
        assert (await event("status"))["devices"]==[]
        p.stdin.write(b"pair\n")
        if initial["locked"]:
            # Test identity in this build's isolated, temporary registry only.
            key=ec.generate_private_key(ec.SECP256R1())
            pub=key.public_key().public_bytes(serialization.Encoding.X962,
                                             serialization.PublicFormat.UncompressedPoint)
            db=sqlite3.connect(state/"devices.sqlite3")
            try:
                db.execute("INSERT INTO devices(pub) VALUES (?)",(pub,))
                db.commit()
                async with aiohttp.ClientSession() as client:
                    origin=initial["endpoint"]
                    async with client.ws_connect(origin+"/stream",origin=origin) as ws:
                        await ws.send_json(dict(type="resume",publicKey=base64.b64encode(pub).decode()))
                        nonce=(await ws.receive_json(timeout=3))["nonce"]
                        proof=key.sign(("DiveRelay/v1|"+nonce).encode(),ec.ECDSA(hashes.SHA256()))
                        await ws.send_json(dict(type="proof",signature=base64.b64encode(proof).decode()))
                        assert (await ws.receive_json(timeout=3))=={"type":"ready"}
                        notice=await ws.receive_json(timeout=3)
                        assert notice["type"]=="locked" and notice["tailnet"] is False
                        assert isinstance(notice["sharing"],bool)
                        assert (await ws.receive(timeout=3)).data==4001
                print("PASS signed locked status without media")
            finally:
                db.execute("DELETE FROM devices WHERE pub=?",(pub,))
                db.commit()
                db.close()
            p.stdin.write(b"stop\n")
            await asyncio.wait_for(p.wait(),8)
            assert b'"event":"pair"' not in await p.stdout.read()
            assert p.returncode==0
            print("PASS frozen service, pairing disabled while locked, clean shutdown")
            return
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
