"""Connection checks shared by Tailscale Serve and direct Headscale hosts."""
import ipaddress

TAILNET = ipaddress.IPv4Network("100.64.0.0/10")


class NetworkIssue(RuntimeError):
    """The GUI uses an action identifier, independent of the display language."""

    def __init__(self, action, message):
        super().__init__(message)
        self.action = action


def check_connected(state):
    backend = state.get("BackendState")
    if backend == "NeedsLogin":
        raise NetworkIssue("connect", "请在 Mac 上打开 Tailscale 并登录，连接后重试。")
    if backend == "NeedsMachineAuth":
        raise NetworkIssue("approval", "这台 Mac 正在等待网络管理员批准。批准后再启动主机。")
    if backend != "Running":
        raise NetworkIssue("connect", "Mac 上的 Tailscale 尚未连接。打开连接开关，看到 Connected 后重试。")


def serve_domain(state):
    check_connected(state)
    domains = state.get("CertDomains")
    if not domains:
        raise NetworkIssue("dns", "私网已连接。选择「IP 直连」可直接配对。若要用域名，在 DNS 控制台开启 MagicDNS 和 HTTPS Certificates。")
    return domains[0]


def tailnet_ip(value):
    if not isinstance(value, str):
        return False
    try:
        return ipaddress.IPv4Address(value) in TAILNET
    except ValueError:
        return False


def direct_address(state, choice, local_addresses):
    """Bind only an address assigned to this Mac, never a phone or control URL."""
    check_connected(state)
    node = state.get("Self") or {}
    assigned = set(node.get("TailscaleIPs") or state.get("TailscaleIPs") or [])
    candidates = {ip for ip in assigned if tailnet_ip(ip)} & set(local_addresses)
    if not candidates:
        raise NetworkIssue("address", "这台 Mac 没有可用的 Tailscale IPv4。请确认已连接，并在菜单栏查看本机的 100.x 地址。")
    if not choice:
        if len(candidates) != 1:
            raise NetworkIssue("address", "检测到多个地址，请填写这台 Mac 的 Tailscale IPv4。")
        choice = next(iter(candidates))
    if choice not in candidates:
        raise NetworkIssue("address", "请填写这台 Mac 的 Tailscale IPv4，或清空输入框自动识别。")
    owner = node.get("UserID")
    if type(owner) is not int or owner <= 0 or node.get("Tags"):
        raise NetworkIssue("account", "请在两端使用同一用户的个人设备连接 Tailscale 或 Headscale。")
    return choice, owner


def same_user(peer, client_ip, owner):
    """Check the local daemon's authenticated peer identity, never HTTP headers."""
    if not tailnet_ip(client_ip) or not isinstance(peer, dict):
        return False
    node = peer.get("Node") or {}
    user = peer.get("UserProfile") or {}
    return (type(owner) is int and owner > 0
            and node.get("User") == user.get("ID") == owner
            and not node.get("Tags")
            and client_ip + "/32" in (node.get("Addresses") or []))
