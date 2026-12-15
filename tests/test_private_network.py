"""No network credentials or running Tailscale daemon required."""
import asyncio
import json
from pathlib import Path
import ssl
import unittest
from unittest.mock import patch
import sys

from aiohttp.test_utils import TestClient, TestServer
from lan import private_ip, server_identity
from private_network import NetworkIssue, direct_address, same_user, serve_domain, tailnet_ip
import relay

MAC = "100.79.21.8"
PHONE = "100.79.21.9"
STATE = {"BackendState":"Running", "Self":{"UserID":9,"TailscaleIPs":[MAC,"fd7a:115c:a1e0::2"]}}
PEER = {"Node":{"User":9,"Addresses":[PHONE+"/32"]},"UserProfile":{"ID":9}}


class NetworkTests(unittest.IsolatedAsyncioTestCase):
    def test_official_setup_actions(self):
        for state, action in [("NeedsLogin","connect"), ("NeedsMachineAuth","approval"),
                              ("Stopped","connect"), ("Running","dns")]:
            with self.subTest(state=state), self.assertRaises(NetworkIssue) as problem:
                serve_domain(dict(STATE,BackendState=state))
            self.assertEqual(problem.exception.action,action)
        self.assertEqual(serve_domain(dict(STATE,CertDomains=["studio.test.ts.net"])),"studio.test.ts.net")

    def test_addresses_bound_to_current_device(self):
        for choice in ["", MAC]:
            self.assertEqual(direct_address(STATE,choice,[MAC]), (MAC,9))
        for choice in [PHONE,"100.128.0.2","192.168.0.5","127.0.0.1","0.0.0.0","public.example",
                       MAC+":8443","https://"+MAC,"100.079.21.8","::", "100.63.255.254"]:
            with self.subTest(choice=choice), self.assertRaises(NetworkIssue):
                direct_address(STATE,choice,[MAC,PHONE])
        with self.assertRaises(NetworkIssue):
            direct_address(STATE,MAC,[PHONE])
        with self.assertRaises(NetworkIssue):
            direct_address(dict(STATE,BackendState="Stopped"),MAC,[MAC])
        self.assertFalse(private_ip(MAC))
        self.assertTrue(tailnet_ip(MAC))

    def test_whois_checks_user_and_source(self):
        self.assertTrue(same_user(PEER,PHONE,9))
        for peer, ip, uid in [(PEER,MAC,9), (PEER,PHONE,10), (PEER,"192.168.0.1",9),
                              (dict(PEER, UserProfile={"ID":29}),PHONE,9),
                              (dict(PEER,Node=dict(PEER["Node"],Tags=["tag:server"])),PHONE,9),
                              ({},PHONE,9)]:
            self.assertFalse(same_user(peer,ip,uid))

    def test_certificate_and_flag_separation(self):
        with self.assertRaises(ValueError):
            server_identity(MAC)
        with self.assertRaises(ValueError):
            server_identity("192.168.1.2",direct=True)
        ctx,digest=server_identity(MAC,direct=True)
        self.assertEqual(len(digest),64)
        self.assertGreaterEqual(ctx.minimum_version,ssl.TLSVersion.TLSv1_2)
        for arg,value in [("--headscale",""),("--headscale="+MAC,MAC)]:
            with patch.object(sys,"argv",["host",arg]):
                args=relay.parse()
                self.assertFalse(args.tailnet)
                self.assertEqual(args.headscale,value)

    async def test_direct_start_never_calls_serve(self):
        import tempfile
        with tempfile.TemporaryDirectory() as tmp:
            with patch.object(sys,"argv",["host","--headscale","--state-dir",tmp]):
                args=relay.parse()
            async def supervise(host,pin,proxy):
                self.assertEqual(host.origin,"https://"+MAC+":8443")
                self.assertEqual(host.args.direct_user,9)
                self.assertFalse(host.tailnet)  # DNS-based lock sign-in stays separate
                self.assertEqual(len(pin),64)
                self.assertIsNone(proxy)
                host.auth.devices.db.close()
            with patch("relay.tailscale",return_value=STATE) as cli, patch("relay.CAPTURE",Path(__file__)), \
                 patch("lan.local_ipv4",return_value={MAC}), patch("relay.web.TCPSite.start"), \
                 patch("relay.start_proxy") as proxy, patch.object(asyncio.get_running_loop(),"add_signal_handler"):
                await relay.run(args,supervise)
                cli.assert_awaited_once_with("status","--json")
                proxy.assert_not_awaited()

    async def test_direct_rejects_loopback_and_ignores_proxy_headers(self):
        import types
        opts=types.SimpleNamespace(state_dir=None,direct_user=9)
        host=relay.Host("",opts,lock_probe=lambda:False)
        self.addCleanup(host.auth.devices.db.close)
        async with TestClient(TestServer(host.app())) as client:
            with patch("relay.tailscale") as cli:
                result=await client.get("/",headers={"Tailscale-User-Login":"somebody","X-Forwarded-For":PHONE})
                self.assertEqual(result.status,403)
                cli.assert_not_awaited()

    async def test_missing_tailscale_installation(self):
        with patch("relay.tailscale_cli",return_value="/nonexistent-skydive-test/tailscale"):
            with self.assertRaises(NetworkIssue) as problem:
                await relay.tailscale("status","--json")
        self.assertEqual(problem.exception.action,"install")

    def test_network_errors_have_localized_copy(self):
        import re
        root=Path(__file__).parents[1]
        strings=json.loads((root/"shared/guide/English.json").read_text())
        for module in ("relay.py","private_network.py"):
            for text in re.findall(r'NetworkIssue\("[a-z]+", "([^"]+)"', (root/module).read_text()):
                self.assertIn(text,strings)
