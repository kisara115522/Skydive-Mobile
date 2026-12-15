"""Tests for the local GUI bridge. No desktop or physical audio is captured."""
import asyncio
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
    async def test_no_retry_and_no_cross_session_response(self,emit):
        s=self.session
        self.actions.request(s,"listen")
        request=emit.call_args.kwargs["request"]
        s.end()
        self.actions.finish(request,True,"stale response")
        self.assertTrue(s.outbox.empty())
        self.assertIsNone(self.actions.pending)
