"""Host-specific TLS identity for QR pairing over a private IPv4 network."""
from datetime import datetime, timezone, timedelta
import ipaddress
import os
import ssl

from cryptography import x509
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import ec
from cryptography.x509.oid import ExtendedKeyUsageOID, NameOID
import ifaddr

from private_network import tailnet_ip


def private_ip(value):
    try:
        addr = ipaddress.IPv4Address(value)
    except ValueError:
        return False
    return any(addr in net for net in PRIVATE_NETWORKS)


PRIVATE_NETWORKS = tuple(ipaddress.IPv4Network(s) for s in
                         ("10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16"))


def local_ipv4():
    return {ip.ip for adapter in ifaddr.get_adapters() for ip in adapter.ips
            if isinstance(ip.ip, str) and tailnet_ip(ip.ip)}


def select_address(choice):
    addresses = []
    for adapter in ifaddr.get_adapters():
        if not adapter.name.startswith("en") and choice == "auto":
            continue
        for ip in adapter.ips:
            if isinstance(ip.ip, str) and private_ip(ip.ip) and ip.ip not in addresses:
                addresses.append(ip.ip)
    if choice != "auto" and choice in addresses:
        return choice
    if choice == "auto" and len(addresses) == 1:
        return addresses[0]
    raise RuntimeError("请用 --lan 指定 Mac 正在使用的局域网 IPv4 地址。可选地址 " +
                       (", ".join(addresses) or "无"))


def server_identity(address, folder=None, *, direct=False):
    if not (tailnet_ip(address) if direct else private_ip(address)):
        raise ValueError("Only private IPv4 addresses are allowed")
    addr = ipaddress.IPv4Address(address)
    context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    context.minimum_version = ssl.TLSVersion.TLSv1_2
    identity = folder / (address+".pem") if folder is not None else None
    if identity and identity.exists():
        cert = x509.load_pem_x509_certificate(identity.read_bytes())
        if cert.not_valid_after_utc <= datetime.now(timezone.utc):
            raise RuntimeError("局域网证书已过期，请更换证书并重新配对。")
        context.load_cert_chain(str(identity))
        return context, cert.fingerprint(hashes.SHA256()).hex()
    now = datetime.now(timezone.utc)
    key = ec.generate_private_key(ec.SECP256R1())
    name = x509.Name([x509.NameAttribute(NameOID.COMMON_NAME, address)])
    cert = (x509.CertificateBuilder().issuer_name(name).subject_name(name)
            .public_key(key.public_key()).serial_number(x509.random_serial_number())
            .not_valid_before(now-timedelta(minutes=5)).not_valid_after(now+timedelta(days=365))
            .add_extension(x509.SubjectAlternativeName([x509.IPAddress(addr)]), critical=False)
            .add_extension(x509.BasicConstraints(ca=False, path_length=None), critical=True)
            .add_extension(x509.KeyUsage(True,False,False,False,False,False,False,None,None),critical=True)
            .add_extension(x509.ExtendedKeyUsage([ExtendedKeyUsageOID.SERVER_AUTH]),critical=False)
            .add_extension(x509.SubjectKeyIdentifier.from_public_key(key.public_key()),critical=False)
            .sign(key, hashes.SHA256()))
    blobs = (cert.public_bytes(serialization.Encoding.PEM),
             key.private_bytes(serialization.Encoding.PEM, serialization.PrivateFormat.PKCS8,
                               serialization.NoEncryption()))
    if identity:
        with os.fdopen(os.open(identity,os.O_CREAT|os.O_WRONLY|os.O_EXCL,0o600),"wb") as f:
            f.write(b"".join(blobs))
        context.load_cert_chain(str(identity))
        return context, cert.fingerprint(hashes.SHA256()).hex()
    # Test fixtures can request a temporary in-memory certificate.
    pipes = []
    try:
        for blob in blobs:
            r,w = os.pipe()
            pipes.append(r)
            with os.fdopen(w,"wb") as pipe:
                pipe.write(blob)
        context.load_cert_chain(*(f"/dev/fd/{fd}" for fd in pipes))
    finally:
        for fd in pipes:
            os.close(fd)
    return context, cert.fingerprint(hashes.SHA256()).hex()
