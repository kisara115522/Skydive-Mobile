"""Exercise the pointer protocol and native bridge without posting desktop input."""
import json
import types
import unittest
from unittest.mock import patch

from desktop import enable_pointer
from media import Screen, Voice
from relay import Host, SocketSession


class PointerTests(unittest.IsolatedAsyncioTestCase):
    def setUp(self):
        self.now = 10.
        self.session = SocketSession(Screen("main", 1920, 12), Voice("meter", lambda: self.now), None)
        self.addAsyncCleanup(self.session.close)
        self.session.acked = self.session.video.frames = 1
        self.session.voice.tick()
        self.events = []
        self.session.pointer = lambda *event: self.events.append(event)
        self.session.click = lambda x, y: self.events.append(("click", x, y))

    def send(self, action, x=.5, y=.5, **fields):
        message = dict(type="pointer", action=action, x=x, y=y, beacon=self.session.voice.beacon)
        message.update(fields)
        with patch("relay.time.monotonic", lambda: self.now):
            self.session.receive(json.dumps(message))

    def test_moves_and_press_share_fresh_tick_but_press_cannot_replay(self):
        self.session.video.rect = (.625, .50, 2.)
        self.send("move", .25, 1)
        self.send("click", .25, 1)
        self.send("down")
        self.send("click", type="click")
        self.send("drag")
        self.send("up")
        self.assertEqual(self.events, [("move", .50, .75), ("click", .50, .75)])

    def test_drag_renewal_and_terminal_position(self):
        self.send("down")
        for i in range(1, 9):
            self.now += .15
            self.session.voice.tick()
            self.send("drag", x=i/10)
        self.send("up", x=.95)
        self.send("drag")
        self.session.cancel_drag()
        self.assertEqual([e[0] for e in self.events], ["down"]+["drag"]*8+["up"])
        self.assertEqual(self.events[-1], ("up", .95, .5))

    def test_unsafe_movement_is_rejected(self):
        for x in [True, False, None, -.01, 1.01, float("nan"), "1"]:
            self.send("down", x)
        self.send("invalid")
        self.send("down", beacon=True)
        self.send("down", beacon=100)
        self.session.acked = 0
        self.send("down")
        self.session.acked = 1
        self.session.video.frames = 0
        self.send("down")
        self.session.video.frames = 1
        self.now += .36
        self.send("down")
        self.assertFalse(self.events)

    def test_timeout_and_stale_up_release_at_last_safe_position(self):
        self.send("down")
        self.send("drag", .7, .4)
        self.now += .4
        self.send("up", .1, .1)
        self.assertEqual(self.events[-1], ("cancel", .7, .4))
        self.session.voice.tick()
        self.send("down", .2, .1)
        self.now += .56
        self.session.voice.tick()
        self.send("drag", 1, 1)
        self.assertEqual(self.events[-1][0], "cancel")
        self.assertAlmostEqual(self.events[-1][1], .2)
        self.assertAlmostEqual(self.events[-1][2], .1)
        self.assertIsNone(self.session.drag_point)

    def test_view_change_and_voice_preempt_drag(self):
        self.send("down")
        self.send("view", type="view", zoom=2)
        self.session.voice.tick()
        self.send("down")
        self.assertEqual([e[0] for e in self.events], ["down", "cancel"])
        self.now += .31
        self.session.voice.tick()
        self.send("down")
        self.send("talk", type="down", press=1)
        self.assertEqual(self.session.voice.id, 1)
        self.session.voice.tick()
        self.send("move")
        self.send("click")
        self.assertEqual([e[0] for e in self.events], ["down", "cancel"]*2)

    @patch("desktop.emit")
    def test_native_opt_in_revocation_and_lock(self, emit):
        host = Host("", types.SimpleNamespace(state_dir=None), lock_probe=lambda: False)
        self.addCleanup(host.auth.devices.db.close)
        host.session, host.device = self.session, b"paired"
        host.auth.devices.remember(host.device)
        enable_pointer(host, True)
        self.send("down")
        enable_pointer(host, False)
        self.session.voice.tick()
        self.send("click")
        enable_pointer(host, True)
        self.send("down")
        host.lock_signal = True
        host.check_lock(force=True)
        self.send("click")
        self.assertEqual([c.kwargs["action"] for c in emit.call_args_list],
                         ["down", "cancel", "down", "cancel"])
        self.assertTrue(self.session.finished.is_set())

    async def test_capability_and_disconnect(self):
        self.send("down")
        ticks = []
        def tick(**payload):
            ticks.append(payload)
            self.session.end()
        self.session.send = tick
        await self.session.monitor()
        self.assertTrue(ticks[0]["pointer"] and ticks[0]["clicks"])
        self.assertEqual([e[0] for e in self.events], ["down", "cancel"])
