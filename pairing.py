"""Device enrollment, proof of possession and local revocation."""
import asyncio
import base64
import hmac
import hashlib
from pathlib import Path
import secrets
import sqlite3
import time

from cryptography.hazmat.primitives import hashes
from cryptography.hazmat.primitives.asymmetric import ec
from cryptography.exceptions import InvalidSignature

HOME = Path.home() / "Library" / "Application Support" / "Skydive Mobile"


class Devices:
    def __init__(self, folder):
        if folder is not None:
            folder.mkdir(parents=True,exist_ok=True,mode=0o700)
        self.db=sqlite3.connect(folder/"devices.sqlite3" if folder else ":memory:",timeout=1)
        self.db.execute("CREATE TABLE IF NOT EXISTS devices (pub BLOB PRIMARY KEY)")
        self.db.commit()

    def known(self,pub):
        return self.db.execute("SELECT 1 FROM devices WHERE pub=?",(pub,)).fetchone() is not None

    def remember(self,pub):
        with self.db:
            self.db.execute("INSERT OR IGNORE INTO devices VALUES (?)",(pub,))

    @staticmethod
    def fingerprint(pub):
        return hashlib.sha256(pub).hexdigest()[:16]

    def list_ids(self):
        return [self.fingerprint(row[0]) for row in self.db.execute("SELECT pub FROM devices ORDER BY rowid")]

    def revoke(self, fingerprint):
        with self.db:
            for (pub,) in self.db.execute("SELECT pub FROM devices").fetchall():
                if hmac.compare_digest(self.fingerprint(pub), fingerprint):
                    self.db.execute("DELETE FROM devices WHERE pub=?", (pub,))
                    return True
        return False

    def revoke_all(self):
        with self.db:
            self.db.execute("DELETE FROM devices")


class Auth:
    def __init__(self,devices):
        self.devices=devices
        self.renew()

    def renew(self):
        self.token=secrets.token_urlsafe(24)
        self.expires=time.monotonic()+300

    def allowed(self,hello,pub):
        if hello.get("type")=="resume":
            return self.devices.known(pub)
        token=hello.get("token")
        return (hello.get("type")=="enroll" and isinstance(token,str) and bool(self.token)
                and time.monotonic()<self.expires and
                hmac.compare_digest(token.encode(),self.token.encode()))

    async def verify(self,ws):
        try:
            hello=await ws.receive_json(timeout=6)
            if not isinstance(hello,dict):
                return None
            pub=base64.b64decode(hello["publicKey"],validate=True)
            if len(pub)!=65 or pub[0]!=4 or not self.allowed(hello,pub):
                return None
            key=ec.EllipticCurvePublicKey.from_encoded_point(ec.SECP256R1(),pub)
            nonce=secrets.token_hex(32)
            await ws.send_json(dict(type="challenge",nonce=nonce))
            reply=await ws.receive_json(timeout=6)
            if not isinstance(reply,dict) or reply.get("type")!="proof":
                return None
            signature=base64.b64decode(reply["signature"],validate=True)
            key.verify(signature,("DiveRelay/v1|"+nonce).encode(),ec.ECDSA(hashes.SHA256()))
            if self.allowed(hello,pub):
                return pub,hello["type"]
        except (KeyError, ValueError, TypeError, TimeoutError, InvalidSignature,
                RecursionError, ConnectionError, asyncio.IncompleteReadError):
            pass
        return None

    def commit(self,pub,method):
        if method=="enroll":
            self.devices.remember(pub)
        # A resumed viewer also dismisses the enrollment sheet. Retire its code.
        self.token=""
