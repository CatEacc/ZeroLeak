#!/bin/sh
set -eu

VLESS_URI="${VLESS_URI:-}"
PROXY_HOST="${PROXY_HOST:-host.docker.internal}"
PROXY_PORT="${PROXY_PORT:-10808}"

apply_kill_switch() {
    TARGET_IP="$1"
    TARGET_PORT="$2"
    echo "[proxy-gate] Applying strict iptables Kill Switch -> allow ONLY ${TARGET_IP}:${TARGET_PORT}"
    iptables -F OUTPUT
    iptables -P OUTPUT DROP
    # Block Docker embedded DNS (127.0.0.11) across ALL ports BEFORE allowing lo
    # (Docker nat OUTPUT DNATs 127.0.0.11:53 to a random ephemeral port before filter OUTPUT)
    iptables -A OUTPUT -d 127.0.0.11 -j DROP
    iptables -A OUTPUT -o lo -j ACCEPT
    iptables -A OUTPUT -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT
    iptables -A OUTPUT -d "$TARGET_IP" -p tcp --dport "$TARGET_PORT" -j ACCEPT
    iptables -A OUTPUT -d "$TARGET_IP" -p udp --dport "$TARGET_PORT" -j ACCEPT
    # Fail-closed startup self-test (inspired by Anthropic devcontainer firewall)
    if curl -s --noproxy "*" --max-time 2 https://1.1.1.1 >/dev/null 2>&1; then
        echo "[proxy-gate] FATAL: Kill Switch self-test FAILED (direct 1.1.1.1 reachable)! Refusing to start." >&2
        exit 1
    fi
    echo "[proxy-gate] Kill Switch ACTIVE & self-test PASSED. All other direct internet & DNS egress is permanently BLOCKED."
}

if [ -n "$VLESS_URI" ]; then
    echo "[proxy-gate] Mode: Built-in Xray 100% Global (Zero host split-routing interference)"
    # Resolve server IP and pin it into /tmp/xray.json BEFORE locking OUTPUT & DNS
    V2X_OUT="$(python3 /vless_to_xray.py "$VLESS_URI")"
    read -r NODE_HOST NODE_IP NODE_PORT <<EOF
$V2X_OUT
EOF
    echo "[proxy-gate] Resolved node: ${NODE_HOST} -> ${NODE_IP}:${NODE_PORT}"
    apply_kill_switch "$NODE_IP" "$NODE_PORT"
    exec /usr/local/bin/xray run -c /tmp/xray.json
else
    echo "[proxy-gate] Mode: Host Local Proxy Forward (${PROXY_HOST}:${PROXY_PORT})"
    PROXY_IP="$(getent ahostsv4 "$PROXY_HOST" | awk 'NR==1{print $1}')"
    if [ -z "$PROXY_IP" ]; then
        PROXY_IP="$(ip route | awk '/default/ {print $3; exit}')"
    fi
    apply_kill_switch "$PROXY_IP" "$PROXY_PORT"
    exec socat TCP-LISTEN:10809,bind=127.0.0.1,reuseaddr,fork TCP:"${PROXY_IP}:${PROXY_PORT}"
fi
