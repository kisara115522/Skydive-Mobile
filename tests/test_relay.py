"""Offline checks for audio gating and the actual HTTP/WebSocket boundary."""
import asyncio
import base64
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import ec
import struct
import os
import types
import unittest
from unittest.mock import patch

from aiohttp import WSMsgType, WSServerHandshakeError
from aiohttp.test_utils import TestClient, TestServer

from media import AUDIO, BH, FRAME, Screen, Voice, blackhole
from relay import Host, port_occupied, start_proxy, stop_proxy


class LayoutTests(unittest.TestCase):
    def test_mixed_pixel_layout_only_for_reported_edges(self):
        from mac_session import backing_layout
        sizes=[(2880,1800),(1600,1000)]
        self.assertEqual(backing_layout([[0,100,1440,900],[1440,0,1600,1000]],sizes),
                         [[0,0,2880,1800],[2880,800,1600,1000]])
        self.assertEqual(backing_layout([[0,1000,1440,900],[0,0,1600,1000]],sizes),
                         [[0,1000,2880,1800],[0,0,1600,1000]])
        self.assertEqual(backing_layout([[0,50,1440,900],[1440,0,1600,1000]],sizes),[])
        self.assertEqual(backing_layout([[0,100,1440,900],[1440,0,1600,1000]],[(1920,1080),sizes[1]]),[])

    def test_relative_layout(self):
        from mac_session import relative_displays
        self.assertEqual(relative_displays({1:(0,0,1440,900),2:(1440,-180,1920,1080)},2),
                         [[1440,0,1920,1080],[0,180,1440,900]])
        self.assertEqual(relative_displays({1:(0,0,1440,900),2:(-1920,0,1920,1080)},1),
                         [[1920,0,1440,900],[0,0,1920,1080]])
        self.assertEqual(relative_displays({1:(0,0,100,100),2:(0,0,100,100)},1),[])
        self.assertEqual(relative_displays({1:(0,0,100,100)},9),[])


class ProxyTest(unittest.IsolatedAsyncioTestCase):
    def test_foreground_and_persistent_ports(self):
        routes = {"TCP": {"443": {}}, "Foreground": {"other": {"TCP": {"8443": {}}}}}
        self.assertTrue(port_occupied(routes, 443))
        self.assertTrue(port_occupied(routes, 8443))
        self.assertFalse(port_occupied(routes, 8444))
        self.assertFalse(port_occupied({"TCP": None, "Foreground": None}, 8443))

    @unittest.skipUnless(os.name == "posix", "POSIX process groups")
    async def test_wrapper_and_server_both_stop(self):
        launch = asyncio.create_subprocess_exec
        async def wrapped(*args, **kwargs):
            self.assertEqual(args[1:], ("serve", "--https=8443", "http://127.0.0.1:12345"))
            self.assertTrue(kwargs["start_new_session"])
            kwargs["stdout"] = asyncio.subprocess.PIPE
            return await launch("/bin/sh", "-c", "sleep 10 & echo $!; wait", **kwargs)
        with patch("relay.asyncio.create_subprocess_exec", new=wrapped):
            p = await start_proxy(8443, 12345)
        child = int(await asyncio.wait_for(p.stdout.readline(), 2))
        self.assertEqual(os.getpgid(child), p.pid)
        await asyncio.wait_for(stop_proxy(p), 3)
        self.assertIsNotNone(p.returncode)
        self.assertEqual(await asyncio.wait_for(p.stdout.read(), 1), b"")


class VoiceTest(unittest.TestCase):
    def setUp(self):
        self.now = 60.
        self.v = Voice("meter", lambda: self.now)
        self.tick = self.v.tick()
        self.assertTrue(self.v.begin(7,self.tick))

    def packet(self,n=0,press=7):
        return AUDIO.pack(press,n,self.tick)+struct.pack("<h",1024)*FRAME

    def test_replay(self):
        self.assertFalse(self.v.feed(b""))
        self.assertFalse(self.v.feed(self.packet(press=8)))
        self.assertTrue(self.v.feed(self.packet(2)))
        self.assertFalse(self.v.feed(self.packet(2)))
        self.assertFalse(self.v.feed(self.packet(1)))
        self.assertEqual(self.v.peak,1024)
        self.v.mute()
        self.assertFalse(self.v.feed(self.packet(3)))
        self.assertFalse(self.v.begin(7,self.tick))
        self.assertTrue(self.v.begin(8,self.tick))
        self.assertFalse(self.v.feed(self.packet(4)))

    def test_heartbeat(self):
        self.now += .36
        self.assertFalse(self.v.feed(self.packet()))
        self.tick = self.v.tick()
        self.v.keep(8,self.tick)
        self.now += .1
        self.v.tick()
        self.assertEqual(self.v.id,0)
        self.assertFalse(self.v.feed(self.packet()))

    def test_meter_never_plays(self):
        self.assertTrue(self.v.feed(self.packet()))
        self.assertEqual(len(self.v.play),0)

    def test_mono_to_stereo_low_watermark_and_mute(self):
        self.v.stream = object()  # a sink without any physical device
        for i in range(30):
            self.v.feed(self.packet(i))
        self.assertEqual(len(self.v.play),FRAME*4*3)
        buf=bytearray(FRAME*4)
        self.v.render(buf,FRAME,None,None)
        self.assertEqual(buf,struct.pack("<hh",1024,1024)*FRAME)
        self.v.mute()
        self.v.render(buf,FRAME,None,None)
        self.assertFalse(any(buf))
        self.assertFalse(self.v.play)

    def test_stall_flushes_old_audio(self):
        self.v.stream = object()
        self.v.feed(self.packet())
        self.now += .09
        buf=bytearray(FRAME*4)
        self.v.render(buf,FRAME,None,None)
        self.assertFalse(any(buf))
        self.assertEqual(len(self.v.play),0)

    def test_no_device_fallback(self):
        def device(name):
            return dict(name=name,max_output_channels=2,max_input_channels=2,hostapi=0)
        for names in (["Speaker"],[BH,BH],[BH+" Copy"]):
            sd=types.SimpleNamespace(query_devices=lambda:[device(n) for n in names],
                  query_hostapis=lambda i:dict(name="Core Audio"),default=types.SimpleNamespace(device=[0,0]))
            with self.assertRaises(RuntimeError):
                blackhole(sd)

    def test_crop_clamps_to_source(self):
        s=Screen("main",1920,12)
        s.crop(-.1,1.2,7)
        self.assertEqual(s.rect,(.125,.875,4))
        s.crop(0,0,float("nan"))
        self.assertEqual(s.rect,(.125,.875,4))
        s.crop(1,1,1)
        self.assertEqual(s.rect,(.5,.5,1))


class PairingTest(unittest.IsolatedAsyncioTestCase):
    async def asyncSetUp(self):
        opts=types.SimpleNamespace(state_dir=None,display="main",width=1280,mbps=6,audio="meter",owner=None)
        self.host=Host("",opts,lock_probe=lambda: False)
        self.key=ec.generate_private_key(ec.SECP256R1())
        self.pub=base64.b64encode(self.key.public_key().public_bytes(
            serialization.Encoding.X962,serialization.PublicFormat.UncompressedPoint)).decode()
        self.client=TestClient(TestServer(self.host.app()))
        await self.client.start_server()
        self.host.origin=str(self.client.make_url("/")).rstrip("/")

    async def asyncTearDown(self):
        if self.host.session:
            await self.host.session.close()
        await self.client.close()

    async def test_tailnet_authorization(self):
        self.host.args.owner="owner@example.com"
        self.assertEqual((await self.client.get("/")).status,403)
        self.assertEqual((await self.client.get("/",headers={"Tailscale-User-Login":"owner@example.com"})).status,200)

    async def connect(self,kind="enroll",token=None,key=None,path="/stream"):
        ws=await self.client.ws_connect(path,origin=self.host.origin)
        await ws.send_json({"type":kind,"publicKey":self.pub,
                            "token":self.host.auth.token if token is None else token})
        msg=await ws.receive()
        if msg.type==WSMsgType.CLOSE:
            return ws,msg
        challenge=msg.json()
        signature=(key or self.key).sign(("DiveRelay/v1|"+challenge["nonce"]).encode(),
                                         ec.ECDSA(hashes.SHA256()))
        await ws.send_json({"type":"proof","signature":base64.b64encode(signature).decode()})
        return ws,await ws.receive()

    async def test_denied(self):
        with self.assertRaises(WSServerHandshakeError):
            await self.client.ws_connect("/stream",origin="https://wrong.example")
        for kwargs in (dict(token="bad"),dict(kind="resume"),
                        dict(key=ec.generate_private_key(ec.SECP256R1()))):
            ws,msg=await self.connect(**kwargs)
            self.assertEqual(msg.data,1008)
            self.assertIsNone(self.host.session)
        self.host.auth.expires=0
        ws,msg=await self.connect()
        self.assertEqual(msg.data,1008)

    async def wait_idle(self):
        async with asyncio.timeout(2):
            while self.host.session:
                await asyncio.sleep(.02)

    async def test_locked_only_signed_device_sees_status(self):
        public=base64.b64decode(self.pub)
        self.host.auth.devices.remember(public)
        self.host.tailnet=True
        self.host.lock_probe=lambda:True
        with patch("relay.mac_session.sharing_enabled",return_value=False), \
                patch("relay.Screen",side_effect=AssertionError("capture during lock")), \
                patch("relay.Voice",side_effect=AssertionError("audio during lock")):
            stale=self.host.auth.token
            _, reject=await self.connect("enroll",token=stale)
            self.assertEqual(reject.data,1008)
            _, reject=await self.connect("resume",key=ec.generate_private_key(ec.SECP256R1()))
            self.assertEqual(reject.data,1008)
            ws,ready=await self.connect("resume")
            self.assertEqual(ready.json(),{"type":"ready"})
            self.assertEqual(await ws.receive_json(),{"type":"locked","sharing":False,"tailnet":True})
            self.assertEqual((await ws.receive()).data,4001)
            self.assertIsNone(self.host.session)
            self.assertFalse(self.host.auth.token)

    async def test_desktop_status_requires_verified_lock_and_ends_on_revoke(self):
        public=base64.b64decode(self.pub)
        self.host.auth.devices.remember(public)
        self.host.tailnet=True
        self.host.tailnet_ip="100.64.1.3"
        with patch("relay.mac_session.sharing_enabled",return_value=True), \
                patch("relay.Screen",side_effect=AssertionError("desktop status captured video")), \
                patch("relay.Voice",side_effect=AssertionError("desktop status captured audio")):
            _,rejected=await self.connect("resume",path="/desktop-status")
            self.assertEqual(rejected.data,1008)
            self.host.lock_probe=lambda:True
            layout=[[1440,0,1920,1080],[0,180,1440,900]]
            with patch("relay.mac_session.display_layout",return_value=layout):
                ws,resp=await self.connect("resume",path="/desktop-status")
            self.assertEqual(resp.json(),dict(type="desktop",sequence=1,tailnetIPv4="100.64.1.3",
                                              locked=True,displays=layout))
            self.assertIsNone(self.host.session)
            self.host.lock_probe=lambda:False
            await ws.send_str("ack:1")
            status=await ws.receive_json(timeout=2)
            self.assertIs(status["locked"],False)
            self.assertEqual(status["sequence"],2)
            self.assertIsNone(self.host.session)
            await ws.send_str("ack:2")
            self.host.auth.devices.revoke_all()
            self.assertEqual((await ws.receive(timeout=2)).data,1008)

    async def test_desktop_status_cannot_enroll_or_accept_commands(self):
        self.host.tailnet=True
        self.host.tailnet_ip="100.64.1.3"
        _,rejected=await self.connect(path="/desktop-status")
        self.assertEqual(rejected.data,1008)
        self.assertFalse(self.host.auth.devices.known(base64.b64decode(self.pub)))
        self.host.auth.devices.remember(base64.b64decode(self.pub))
        self.host.lock_probe=lambda:True
        with patch("relay.mac_session.sharing_enabled",return_value=True):
            ws,resp=await self.connect("resume",path="/desktop-status")
            self.assertEqual(resp.json()["type"],"desktop")
            await ws.send_json({"type":"skydive","action":"listen"})
            self.assertEqual((await ws.receive(timeout=2)).data,1008)
            self.assertIsNone(self.host.session)

    async def test_lock_mutes_and_reconnects_only_after_unlock(self):
        async def idle(_):
            await asyncio.Event().wait()
        with patch.object(Screen,"recv",idle),patch("relay.mac_session.sharing_enabled",return_value=True):
            ws,_=await self.connect()
            first=await ws.receive_json()
            await ws.send_json(dict(type="down",press=1,beacon=first["beacon"]))
            while (await ws.receive_json())["type"]!="gate":
                pass
            old=self.host.session
            self.host.lock_signal=True
            self.host.check_lock(force=True)
            self.assertTrue(old.finished.is_set())
            self.assertEqual(old.voice.id,0)
            locked=await ws.receive_json()
            self.assertEqual(locked,dict(type="locked",sharing=True,tailnet=False))
            self.assertEqual((await ws.receive()).data,4001)
            await self.wait_idle()
            self.host.lock_signal=False
            again,ready=await self.connect("resume")
            self.assertEqual(ready.json()["type"],"ready")
            self.assertEqual((await again.receive_json())["press"],0)
            await again.close()
            await self.wait_idle()

    async def test_enroll_resume_and_revoke(self):
        async def idle(_):
            await asyncio.Event().wait()
        with patch.object(Screen,"recv",idle):
            token=self.host.auth.token
            ws,msg=await self.connect()
            self.assertEqual(msg.json()["type"],"ready")
            first=await ws.receive_json()
            self.assertEqual(first["type"],"tick")
            await ws.send_json(dict(type="down",press=1,beacon=first["beacon"]))
            while (await ws.receive_json())["type"]!="gate":
                pass
            voice=self.host.session.voice
            self.assertEqual(voice.id,1)
            busy,reject=await self.connect("resume")
            self.assertEqual(reject.data,1013)
            await ws.close()
            await self.wait_idle()
            self.assertEqual(voice.id,0)
            _,reject=await self.connect(token=token)
            self.assertEqual(reject.data,1008)
            self.host.auth.renew()
            unused=self.host.auth.token
            self.assertTrue(unused)
            ws,msg=await self.connect("resume")
            self.assertEqual(self.host.auth.token,"")
            self.assertEqual(msg.json()["type"],"ready")
            self.assertEqual(self.host.session.voice.id,0)
            await ws.close()
            await self.wait_idle()
            _,reject=await self.connect(token=unused)
            self.assertEqual(reject.data,1008)
            self.host.auth.devices.revoke_all()
            _,msg=await self.connect("resume")
            self.assertEqual(msg.data,1008)


if __name__=="__main__":
    unittest.main()
