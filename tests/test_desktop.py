"""Tests for the local GUI bridge. No desktop or physical audio is captured."""
import asyncio
import json
import unittest
from unittest.mock import patch

from desktop import Actions
from media import Screen, Voice, MIC, output_device
from pairing import Devices
from relay import SocketSession


class IdentityTests(unittest.TestCase):
    def test_revoke_exact_device(self):
        db=Devices(None)
        self.addCleanup(db.db.close)
        db.remember(b"first")
        db.remember(b"second")
        ids=db.list_ids()
        self.assertEqual(len(ids),2)
        self.assertFalse(db.revoke(ids[1][:5]))
        self.assertTrue(db.revoke(ids[0]))
        self.assertEqual(db.list_ids(),ids[1:])
        self.assertFalse(db.known(b"first"))
        self.assertTrue(db.known(b"second"))

    def test_integrated_audio_never_uses_system_output(self):
        class SD:
            default=type("Default",(),{"device":[0,0]})
            @staticmethod
            def query_devices():
                return [dict(name=n,hostapi=0,max_input_channels=2,max_output_channels=2)
                        for n in ("Speaker",MIC)]
            @staticmethod
            def query_hostapis(i):
                return dict(name="Core Audio")
        self.assertEqual(output_device(SD,MIC),1)
        SD.default.device=[0,1]
        with self.assertRaises(RuntimeError):
            output_device(SD,MIC)


class Controls(unittest.IsolatedAsyncioTestCase):
    async def asyncSetUp(self):
        self.session=SocketSession(Screen("main",1920,12),Voice("meter"),None)
        self.actions=Actions()
        self.session.skydive=self.actions.request
        self.addAsyncCleanup(self.session.close)

    async def test_delayed_heartbeats_keep_video_only(self):
        s=self.session
        now=10.
        s.voice.clock=lambda:now
        s.pong=now
        first=s.voice.tick()
        self.assertTrue(s.voice.begin(1,first))
        with patch("relay.time.monotonic",lambda:now):
            for i in range(1,61):
                now=10+i*.12
                beacon=s.voice.tick()
                if i>=4:
                    delayed=beacon-4
                    s.receive('{"type":"pong","press":1,"beacon":%d}' % delayed)
                    self.assertEqual(s.pong,now)
                    self.assertFalse(s.voice.fresh(delayed))
                    self.assertEqual(s.voice.id,0)
            last=s.pong
            now+=.1
            for invalid in (delayed,delayed-1,beacon+1,True,None):
                s.receive(json.dumps(dict(type="pong",press=0,beacon=invalid)))
            self.assertEqual(s.pong,last)
            now+=5
            s.receive('{"type":"pong","press":0,"beacon":%d}' % beacon)
            self.assertEqual(s.pong,last)
            await s.monitor()
        self.assertTrue(s.timed_out)
        self.assertTrue(s.finished.is_set())

    async def test_stalled_heartbeat_writer_leaves_room_for_control(self):
        s=self.session
        for i in range(36):
            s.send(type="tick",beacon=i)
        s.send(type="gate",press=0)
        self.assertEqual(s.outbox.qsize(),2)
        self.assertFalse(s.finished.is_set())

    async def test_click_only_after_display_ack_and_with_fresh_coordinates(self):
        s=self.session
        events=[]
        s.click=lambda x,y:events.append((x,y))
        s.voice.tick()
        raw='{"type":"click","x":0.25,"y":1,"beacon":1}'
        s.receive(raw)
        s.video.frames=4
        s.receive(raw)
        s.acked=1
        s.video.rect=(.625,.5,2)
        for bad in ("true","null","-1","1.01","NaN"):
            s.receive(raw.replace("0.25",bad))
        s.lock_check=lambda:True
        s.receive(raw)
        self.assertEqual(events,[])
        s.lock_check=lambda:False
        s.receive(raw)
        s.receive(raw)
        self.assertEqual(events,[(.5,.75)])
        s.click=None
        s.voice.tick()
        s.receive(raw.replace('"beacon":1','"beacon":2'))
        self.assertEqual(len(events),1)

    @patch("desktop.emit")
    async def test_only_live_fresh_and_explicit_actions(self,emit):
        s=self.session
        b=s.voice.tick()
        self.assertEqual(b,1)
        command='{"type":"skydive","action":"open","beacon":1}'
        s.receive(command)
        self.assertFalse(emit.called)
        s.video.frames=1
        s.receive(command.replace('"open"','"arbitrary"'))
        s.receive(command.replace('1','42'))
        self.assertFalse(emit.called)
        s.receive(command)
        self.assertEqual(emit.call_count,1)
        s.receive(command)
        self.assertEqual(emit.call_count,1)
        request=emit.call_args.kwargs["request"]
        self.actions.finish("unrelated",True,"not this command")
        self.assertIsNotNone(self.actions.pending)
        self.actions.finish(request,False,"unchecked")
        self.assertIsNone(self.actions.pending)
        s.end()
        s.receive(command)
        self.assertEqual(emit.call_count,1)

    @patch("desktop.emit")
    async def test_each_shortcut_is_one_explicit_command(self,emit):
        s=self.session
        s.video.frames=1
        for action in ("listen","end","shortcut"):
            beacon=s.voice.tick()
            s.last_action=0
            raw=json.dumps(dict(type="skydive",action=action,beacon=beacon))
            s.receive(raw)
            s.receive(raw)
            emit.assert_called_once()
            self.assertEqual(emit.call_args.kwargs["action"],action)
            self.actions.finish(emit.call_args.kwargs["request"],True,"sent")
            emit.reset_mock()
        s.last_action=0
        s.receive(json.dumps(dict(type="skydive",action="cmd+shift+.",beacon=s.voice.tick())))
        emit.assert_not_called()

    @patch("desktop.emit")
    async def test_no_retry_and_no_cross_session_response(self,emit):
        s=self.session
        self.actions.request(s,"listen")
        request=emit.call_args.kwargs["request"]
        s.end()
        self.actions.finish(request,True,"stale response")
        self.assertTrue(s.outbox.empty())
        self.assertIsNone(self.actions.pending)
