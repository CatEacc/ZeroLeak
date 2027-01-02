#!/bin/sh
set -eu

VLESS_URI="${VLESS_URI:-}"
PROXY_HOST="${PROXY_HOST:-host.docker.internal}"
PROXY_PORT="${PROXY_PORT:-10808}"

apply_kill_switch() {
    TARGET_IPS="$1"
    TARGET_PORT="$2"
    echo "[proxy-gate] Applying strict iptables Kill Switch -> allow ONLY ${TARGET_IPS}:${TARGET_PORT}"
    iptables -F OUTPUT
    iptables -P OUTPUT DROP
    # Block Docker embedded DNS (127.0.0.11) across ALL ports BEFORE allowing lo
    # Use REJECT for instant <1ms fast-fail on accidental libc DNS probes (fallback DROP if xt_REJECT unavailable)
    iptables -A OUTPUT -d 127.0.0.11 -j REJECT 2>/dev/null || iptables -A OUTPUT -d 127.0.0.11 -j DROP
    iptables -A OUTPUT -o lo -j ACCEPT
    iptables -A OUTPUT -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT
    OLD_IFS="$IFS"
    IFS=','
    for ip in $TARGET_IPS; do
        [ -n "$ip" ] || continue
        iptables -A OUTPUT -d "$ip" -p tcp --dport "$TARGET_PORT" -j ACCEPT
        iptables -A OUTPUT -d "$ip" -p udp --dport "$TARGET_PORT" -j ACCEPT
    done
    IFS="$OLD_IFS"
    # Fail-closed startup self-test (inspired by Anthropic devcontainer firewall)
    if curl -s --noproxy "*" --max-time 2 https://1.1.1.1 >/dev/null 2>&1; then
        echo "[proxy-gate] FATAL: Kill Switch self-test FAILED (direct 1.1.1.1 reachable)! Refusing to start." >&2
        exit 1
    fi
    echo "[proxy-gate] Kill Switch ACTIVE & self-test PASSED. All other direct internet & DNS egress is permanently BLOCKED."
}

if [ -n "$VLESS_URI" ]; then
    echo "[proxy-gate] Mode: Built-in Xray 100% Global (Zero host split-routing interference)"
    # Resolve all server IPv4 A records and pin them into /tmp/xray.json BEFORE locking OUTPUT & DNS
    V2X_OUT="$(python3 /vless_to_xray.py "$VLESS_URI")"
    read -r NODE_HOST NODE_IPS NODE_PORT <<EOF
$V2X_OUT
EOF
    echo "[proxy-gate] Resolved node: ${NODE_HOST} -> ${NODE_IPS}:${NODE_PORT}"
    apply_kill_switch "$NODE_IPS" "$NODE_PORT"
    exec /usr/local/bin/xray run -c /tmp/xray.json
else
    echo "[proxy-gate] Mode: Host Local Proxy Forward (${PROXY_HOST}:${PROXY_PORT})"
    case "$PROXY_HOST" in
        127.*|localhost)
            echo "[proxy-gate] FATAL: PROXY_HOST cannot be '${PROXY_HOST}' (container loopback cannot reach host proxy). Use host.docker.internal or your host LAN IPv4." >&2
            exit 1
            ;;
    esac
    PROXY_IP="$(python3 -c 'import socket,sys; print(socket.getaddrinfo(sys.argv[1], None, socket.AF_INET)[0][4][0])' "$PROXY_HOST" 2>/dev/null || true)"
    if [ -z "$PROXY_IP" ]; then
        PROXY_IP="$(ip route 2>/dev/null | awk '/default/ {print $3; exit}')"
    fi
    case "$PROXY_IP" in
        ""|127.*|localhost)
            echo "[proxy-gate] FATAL: Failed to resolve valid host proxy IPv4 for PROXY_HOST='${PROXY_HOST}' (resolved='${PROXY_IP:-empty}'). Check Docker host-gateway or specify host LAN IPv4." >&2
            exit 1
            ;;
    esac
    echo "[proxy-gate] Resolved host proxy: ${PROXY_HOST} -> ${PROXY_IP}:${PROXY_PORT}"
    apply_kill_switch "$PROXY_IP" "$PROXY_PORT"
    exec socat TCP-LISTEN:10809,bind=127.0.0.1,reuseaddr,fork TCP:"${PROXY_IP}:${PROXY_PORT}"
fi
