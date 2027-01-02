#!/usr/bin/env python3
import ipaddress, json, os, socket, sys, urllib.parse

def resolve_ipv4_list(host: str, port: int) -> list:
    try:
        ip_obj = ipaddress.ip_address(host)
        if ip_obj.version == 6:
            raise SystemExit(f"[proxy-gate] 沙箱已禁用 IPv6，暂不支持纯 IPv6 节点地址 ({host})，请换用 IPv4 或域名节点。")
        return [str(ip_obj)]
    except ValueError:
        pass
    try:
        infos = socket.getaddrinfo(host, port, socket.AF_INET, socket.SOCK_STREAM)
        ips = []
        for item in infos:
            ip = item[4][0]
            if ip and ip not in ips:
                ips.append(ip)
        if ips:
            return ips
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

    resolved_ips = resolve_ipv4_list(host, port)
    net = get("type", "tcp").lower()
    if net == "splithttp":
        net = "xhttp"
    sec = get("security", "none")
    flow = get("flow", "")
    enc = get("encryption", "none")
    sni_val = get("sni") or get("host") or host
    alpn_raw = get("alpn", "")
    alpn_list = [x.strip() for x in alpn_raw.split(",") if x.strip()] if alpn_raw else []
    allow_insecure = get("allowInsecure", "").lower() in ("1", "true")
    pbk_val = get("pbk", "").replace(" ", "+")
    pqv_val = get("pqv", "").replace(" ", "+")

    stream = {"network": net, "security": sec}
    if sec == "reality":
        stream["realitySettings"] = {
            "serverName": sni_val,
            "fingerprint": get("fp", "chrome"),
            "publicKey": pbk_val,
            "shortId": get("sid", ""),
            "spiderX": get("spx", "/"),
        }
        if pqv_val:
            stream["realitySettings"]["mldsa65Verify"] = pqv_val
    elif sec == "tls":
        tls_cfg = {
            "serverName": sni_val,
            "fingerprint": get("fp", "chrome"),
        }
        if alpn_list:
            tls_cfg["alpn"] = alpn_list
        if allow_insecure:
            tls_cfg["allowInsecure"] = True
        stream["tlsSettings"] = tls_cfg

    if net == "ws":
        stream["wsSettings"] = {"path": get("path", "/"), "headers": {"Host": get("host") or sni_val}}
    elif net == "httpupgrade":
        stream["httpupgradeSettings"] = {"path": get("path", "/"), "host": get("host") or sni_val}
    elif net == "xhttp":
        xhttp_cfg = {"path": get("path", "/"), "host": get("host") or sni_val, "mode": get("mode", "auto")}
        extra_raw = get("extra", "")
        if extra_raw:
            try:
                xhttp_cfg["extra"] = json.loads(extra_raw)
            except Exception:
                pass
        stream["xhttpSettings"] = xhttp_cfg
    elif net == "grpc":
        stream["grpcSettings"] = {"serviceName": get("serviceName", "")}

    user_obj = {"id": uid, "encryption": enc}
    if flow:
        user_obj["flow"] = flow

    vnext_list = [{"address": ip, "port": port, "users": [user_obj]} for ip in resolved_ips]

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
                "settings": {"vnext": vnext_list},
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
    os.chmod("/tmp/xray.json", 0o600)
    print(f"{host} {','.join(resolved_ips)} {port}")

if __name__ == "__main__":
    main()
