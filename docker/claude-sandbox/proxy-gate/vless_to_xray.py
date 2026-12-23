#!/usr/bin/env python3
import ipaddress, json, socket, sys, urllib.parse

def resolve_ipv4(host: str, port: int) -> str:
    try:
        ipaddress.ip_address(host)
        return host
    except ValueError:
        pass
    try:
        infos = socket.getaddrinfo(host, port, socket.AF_INET, socket.SOCK_STREAM)
        if infos:
            return infos[0][4][0]
    except OSError:
        pass
    raise SystemExit(f"[proxy-gate] 无法将节点域名 {host} 解析为 IPv4 地址，已中止启动，请检查节点域名或宿主机 DNS。")

def main():
    uri = sys.argv[1].strip()
    if not uri.startswith("vless://"):
        raise SystemExit("Only vless:// URI is supported in built-in Xray mode.")
    u = urllib.parse.urlparse(uri)
    uid = u.username
    host = u.hostname
    if not uid or not host:
        raise SystemExit("Invalid vless:// URI: missing UUID or host.")
    port = u.port or 443
    qs = urllib.parse.parse_qs(u.query)
    get = lambda k, d="": (qs.get(k) or [d])[0]

    resolved_ip = resolve_ipv4(host, port)
    net = get("type", "tcp")
    sec = get("security", "none")
    flow = get("flow", "")
    enc = get("encryption", "none")

    stream = {"network": net, "security": sec}
    if sec == "reality":
        stream["realitySettings"] = {
            "serverName": get("sni", host),
            "fingerprint": get("fp", "chrome"),
            "publicKey": get("pbk", ""),
            "shortId": get("sid", ""),
            "spiderX": get("spx", "/"),
        }
        if get("pqv"):
            stream["realitySettings"]["mldsa65Verify"] = get("pqv")
    elif sec == "tls":
        stream["tlsSettings"] = {
            "serverName": get("sni", host),
            "fingerprint": get("fp", "chrome"),
        }

    if net == "ws":
        stream["wsSettings"] = {"path": get("path", "/"), "headers": {"Host": get("host", get("sni", host))}}
    elif net == "xhttp":
        stream["xhttpSettings"] = {"path": get("path", "/"), "host": get("host", get("sni", host)), "mode": get("mode", "auto")}
    elif net == "grpc":
        stream["grpcSettings"] = {"serviceName": get("serviceName", "")}

    user_obj = {"id": uid, "encryption": enc}
    if flow:
        user_obj["flow"] = flow

    cfg = {
        "log": {"loglevel": "warning"},
        "inbounds": [
            {
                "tag": "mixed-in",
                "listen": "127.0.0.1",
                "port": 10809,
                "protocol": "mixed",
                "settings": {"udp": True},
                "sniffing": {"enabled": True, "destOverride": ["http", "tls", "quic"]},
            }
        ],
        "outbounds": [
            {
                "tag": "proxy",
                "protocol": "vless",
                "settings": {"vnext": [{"address": resolved_ip, "port": port, "users": [user_obj]}]},
                "streamSettings": stream,
            },
            {"tag": "block", "protocol": "blackhole", "settings": {}},
        ],
        "routing": {
            "domainStrategy": "AsIs",
            "rules": [
                {"type": "field", "network": "udp", "port": "443", "outboundTag": "block"},
                {"type": "field", "port": "3478,19302", "outboundTag": "block"},
                {"type": "field", "inboundTag": ["mixed-in"], "outboundTag": "proxy"},
            ],
        },
    }

    with open("/tmp/xray.json", "w", encoding="utf-8") as f:
        json.dump(cfg, f, indent=2)
    print(f"{host} {resolved_ip} {port}")

if __name__ == "__main__":
    main()
