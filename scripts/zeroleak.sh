#!/usr/bin/env bash
# ZeroLeak CLI (macOS / Linux) - 6-point IP purity check + isolated native Chrome/Chromium or AI CLI shell
# Usage:
#   bash zeroleak.sh [--name claude_main] [--proxy socks5://127.0.0.1:10808] [--mode browser|terminal|check] [--url https://claude.ai]

set -euo pipefail
export PYTHONUTF8=1
export PYTHONIOENCODING=utf-8

NAME="claude_main"
PROXY="socks5://127.0.0.1:10808"
MODE="browser"
URL="https://claude.ai"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --name)  NAME="$2"; shift 2 ;;
    --proxy) PROXY="$2"; shift 2 ;;
    --mode)  MODE="$2"; shift 2 ;;
    --url)   URL="$2"; shift 2 ;;
    *) echo "Unknown argument: $1"; exit 1 ;;
  esac
done

if [[ ! "$NAME" =~ ^[a-zA-Z0-9_-]{1,40}$ ]]; then
  echo "[ERR] Invalid profile name: $NAME"; exit 1
fi
case "$MODE" in
  browser|terminal|check) ;;
  *) echo "[ERR] Invalid --mode: $MODE (expected: browser|terminal|check)"; exit 1 ;;
esac
if [[ "$URL" != "about:blank" ]]; then
  if [[ ! "$URL" =~ ^https?://[^\"\'\<\>[:space:]]+$ ]]; then
    echo "[ERR] Invalid --url: $URL (only about:blank or valid http/https URL without quotes or whitespace allowed)"
    exit 1
  fi
fi
PROXY_RE='^(http|https|socks5|socks5h)://([^/@[:space:]]+@)?(\[[0-9a-fA-F:]+\]|[a-zA-Z0-9.-]+):[0-9]{1,5}$'
if [[ ! "$PROXY" =~ $PROXY_RE ]]; then
  echo "[ERR] Invalid proxy URL: $PROXY (expected scheme://host:port)"; exit 1
fi
if [[ "$MODE" == "browser" && "$PROXY" == *"@"* ]]; then
  echo "[ERR] Chrome/Chromium --proxy-server does not support user:pass@ proxy auth. Please forward via a local unauthenticated v2rayN/Clash port, or use --mode terminal|check."
  exit 1
fi

CURL_PROXY="${PROXY/#socks5:\/\//socks5h://}"

ESC="$(printf '\033')"
R="${ESC}[0m"
B="${ESC}[1m"

print_cateacc_logo() {
  awk -v stops="0,245,212;0,187,249;155,93,229;241,91,181;255,94,91;255,159,28" -v esc="$ESC" -v rs="$R" -v bd="$B" '
  BEGIN {
    n = split(stops, arr, ";")
    for (i = 1; i <= n; i++) {
      split(arr[i], rgb, ",")
      sr[i] = rgb[1]; sg[i] = rgb[2]; sb[i] = rgb[3]
    }
  }
  {
    line = $0; len = length(line)
    printf "  %s", bd
    for (j = 1; j <= len; j++) {
      ch = substr(line, j, 1)
      if (ch == " ") { printf " "; continue }
      t = (j - 1) / 41.0; if (t > 1) t = 1
      pos = t * (n - 1) + 1; idx = int(pos); if (idx >= n) idx = n - 1
      f = pos - idx
      r = int(sr[idx] + (sr[idx+1] - sr[idx]) * f + 0.5)
      g = int(sg[idx] + (sg[idx+1] - sg[idx]) * f + 0.5)
      b = int(sb[idx] + (sb[idx+1] - sb[idx]) * f + 0.5)
      printf "%s[38;2;%d;%d;%dm%s", esc, r, g, b, ch
    }
    printf "%s\n", rs
  }
  ' <<'BANNER'
   ______      __  ______               
  / ____/___ _/ /_/ ____/___ ___________
 / /   / __ `/ __/ __/ / __ `/ ___/ ___/
/ /___/ /_/ / /_/ /___/ /_/ / /__/ /__  
\____/\__,_/\__/_____/\__,_/\___/\___/  
BANNER
}

echo ""
print_cateacc_logo
printf "  %s猫e/acc (CatEacc)%s · ZeroLeak CLI 6-Point AI Sandbox %sv1.1.4%s\n" "${B}${ESC}[38;2;57;208;216m" "$R" "${B}${ESC}[38;2;245;197;66m" "$R"
printf "  %s──────────────────────────────────────────────────────────%s\n" "${ESC}[38;2;255;94;168m" "$R"
printf "  %sProfile:%s %s  |  %sProxy:%s %s\n" "${ESC}[38;2;121;192;255m" "$R" "$NAME" "${ESC}[38;2;121;192;255m" "$R" "$PROXY"
printf "  %s──────────────────────────────────────────────────────────%s\n" "${ESC}[38;2;255;94;168m" "$R"

# 1. Proxy Port Alive (strip IPv6 brackets cleanly & probe via Python socket for IPv4/IPv6 portability)
read -r P_HOST P_PORT P_ALIVE < <(python3 -c '
import socket, sys, urllib.parse
u = urllib.parse.urlsplit(sys.argv[1])
h = u.hostname or ""
p = u.port or 0
if not h or not (1 <= p <= 65535):
    sys.exit(1)
alive = 0
try:
    with socket.create_connection((h, p), timeout=1.5):
        alive = 1
except OSError:
    alive = 0
print(h, p, alive)
' "$PROXY" 2>/dev/null) || {
  echo "[FAIL] 1. Invalid proxy URL (${PROXY}). Expected scheme://host:port (1-65535)."
  exit 1
}
if [[ "$P_ALIVE" != "1" ]]; then
  echo "[FAIL] 1. Proxy port offline (${P_HOST}:${P_PORT}). Launch blocked to prevent IP leak."
  exit 1
fi
echo "[PASS] 1. Proxy port online: ${P_HOST}:${P_PORT}"

# 2-4. Exit IP Purity (ip-api.com + ipapi.is dual-DB cross-check), Timezone, Language
RAW=$(NO_PROXY="" no_proxy="" curl -q -sS --max-time 8 --noproxy "" --proxy "$CURL_PROXY" "http://ip-api.com/json/?fields=status,country,countryCode,city,timezone,isp,hosting,proxy,query" || true)
IP_OK=0
EXIT_IP=""
EXIT_LINE="[WARN] 2. IP purity lookup failed"
TZ_VAL="America/Los_Angeles"
LANG_VAL="en-US"

if [[ "$RAW" == \{* ]]; then
  eval "$(RAW_JSON="$RAW" python3 - <<'PY'
import os, json, shlex
try:
    d = json.loads(os.environ["RAW_JSON"])
except Exception:
    d = {}
if d.get("status") == "success":
    cc = str(d.get("countryCode", "US"))
    lm = {"US":"en-US","GB":"en-GB","CA":"en-CA","AU":"en-AU","JP":"ja-JP","TW":"zh-TW","HK":"zh-HK","SG":"en-SG","KR":"ko-KR","DE":"de-DE","FR":"fr-FR"}
    ip = str(d.get("query", ""))
    tz = str(d.get("timezone", "America/Los_Angeles"))
    print("IP_OK=1")
    print(f"EXIT_IP={shlex.quote(ip)}")
    print(f"TZ_VAL={shlex.quote(tz)}")
    print(f"LANG_VAL={shlex.quote(lm.get(cc, 'en-US'))}")
PY
)"
fi

if [[ "$IP_OK" -eq 1 && -n "$EXIT_IP" ]]; then
  RAW2=$(NO_PROXY="" no_proxy="" curl -q -sS --max-time 6 --noproxy "" --proxy "$CURL_PROXY" "https://api.ipapi.is/?q=${EXIT_IP}" || true)
  eval "$(RAW_JSON="$RAW" RAW2_JSON="$RAW2" python3 - <<'PY'
import os, json, shlex
d1 = json.loads(os.environ["RAW_JSON"])
d2 = {}
try:
    raw2 = os.environ.get("RAW2_JSON", "")
    if raw2.startswith("{"):
        d2 = json.loads(raw2)
except Exception:
    d2 = {}
res1 = (not d1.get("hosting")) and (not d1.get("proxy"))
same_ip = (not d2.get("ip")) or (str(d2.get("ip")).strip() == str(d1.get("query", "")).strip())
if d2 and (not d2.get("error")) and same_ip and ("is_datacenter" in d2 or "is_proxy" in d2 or "is_vpn" in d2):
    res2 = (not d2.get("is_datacenter")) and (not d2.get("is_proxy")) and (not d2.get("is_vpn")) and (not d2.get("is_tor"))
    res = res1 and res2
    db_note = "ip-api+ipapi.is"
else:
    res = res1
    db_note = "ip-api"
tag = "Residential/ISP" if res else "Datacenter/Proxy"
st = "PASS" if res else "WARN"
summary = f"[{st}] 2. Exit IP: {d1.get('query', '')} | {tag} ({db_note}) | {d1.get('country', '')} {d1.get('city', '')} | {d1.get('isp', '')}"
print(f"EXIT_LINE={shlex.quote(summary)}")
PY
)"
fi

printf '%s\n' "$EXIT_LINE"
if [[ "$IP_OK" -eq 1 ]]; then
  echo "[PASS] 3. Timezone aligned: ${TZ_VAL}"
  echo "[PASS] 4. Language aligned: ${LANG_VAL} (native browser kernel)"
else
  echo "[WARN] 3. Timezone fallback: ${TZ_VAL} (IP lookup failed)"
  echo "[WARN] 4. Language fallback: ${LANG_VAL} (IP lookup failed)"
fi
echo "[INFO] 5. WebRTC leak guard (applied on browser launch): disable_non_proxied_udp + disable QUIC"

# 6. AI Reachability
C_CODE=$(NO_PROXY="" no_proxy="" curl -q -sS -o /dev/null -w "%{http_code}" --max-time 6 --noproxy "" --proxy "$CURL_PROXY" "https://claude.ai/" || echo "000")
G_CODE=$(NO_PROXY="" no_proxy="" curl -q -sS -o /dev/null -w "%{http_code}" --max-time 6 --noproxy "" --proxy "$CURL_PROXY" "https://chatgpt.com/" || echo "000")
echo "[INFO] 6. AI Reachability: Claude=${C_CODE} | ChatGPT=${G_CODE}"

if [[ "$MODE" == "check" ]]; then
  if [[ "$IP_OK" -ne 1 ]]; then
    echo "[FAIL] Exit IP probe failed; check your proxy node before logging into high-value accounts."
    exit 1
  fi
  exit 0
fi

if [[ "$MODE" == "terminal" ]]; then
  HTTP_PROXY_URL="$PROXY"
  if [[ "$HTTP_PROXY_URL" =~ ^socks5h?:// ]]; then
    HTTP_PROXY_URL="http://${HTTP_PROXY_URL#*://}"
  fi
  if ! NO_PROXY="" no_proxy="" curl -q -sS --max-time 4 -o /dev/null --noproxy "" --proxy "$HTTP_PROXY_URL" "https://claude.ai/" 2>/dev/null; then
    echo "[ERR] HTTP proxy probe failed on ${HTTP_PROXY_URL}. Claude Code requires an HTTP proxy (v2rayN 10808 / Clash 7897 mixed ports support HTTP)."
    exit 1
  fi
  echo ""
  echo "Launching isolated subshell with HTTP(S)_PROXY=${HTTP_PROXY_URL}, ALL_PROXY=${CURL_PROXY}, NODE_USE_ENV_PROXY=1, DISABLE_TELEMETRY=1, TZ=${TZ_VAL}..."
  exec env HTTP_PROXY="$HTTP_PROXY_URL" HTTPS_PROXY="$HTTP_PROXY_URL" ALL_PROXY="$CURL_PROXY" \
    http_proxy="$HTTP_PROXY_URL" https_proxy="$HTTP_PROXY_URL" all_proxy="$CURL_PROXY" \
    NODE_USE_ENV_PROXY=1 \
    DISABLE_TELEMETRY=1 DO_NOT_TRACK=1 CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC=1 \
    NO_PROXY="localhost,127.0.0.1" no_proxy="localhost,127.0.0.1" \
    TZ="$TZ_VAL" LANG="${LANG_VAL}.UTF-8" \
    "${SHELL:-/bin/bash}"
fi

# Launch isolated native browser
PROFILE_DIR="${HOME}/.local/share/zeroleak/profiles/${NAME}"
mkdir -p "$PROFILE_DIR"

CHROME_BIN=""
if [[ "$(uname -s)" == "Darwin" ]]; then
  for p in "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" \
           "/Applications/Microsoft Edge.app/Contents/MacOS/Microsoft Edge" \
           "/Applications/Brave Browser.app/Contents/MacOS/Brave Browser"; do
    [[ -x "$p" ]] && CHROME_BIN="$p" && break
  done
else
  for p in google-chrome chromium chromium-browser microsoft-edge brave-browser; do
    command -v "$p" >/dev/null 2>&1 && CHROME_BIN="$(command -v "$p")" && break
  done
fi

if [[ -z "$CHROME_BIN" ]]; then
  echo "[ERR] No Chrome/Edge/Brave binary found."; exit 1
fi

CHROME_PROXY="${PROXY/#socks5h:\/\//socks5://}"
PROXY_HOST="$(printf '%s' "$P_HOST" | tr -d '[]')"
[[ -z "$PROXY_HOST" ]] && PROXY_HOST="127.0.0.1"
EXTRA_FLAGS=(--disable-sync)
if [[ "$CHROME_BIN" == *"Edge"* || "$CHROME_BIN" == *"edge"* ]]; then
  EXTRA_FLAGS+=(--disable-features=msImplicitSignIn,msEdgeAccountConsistency --no-service-autorun --disable-background-mode)
fi
TZ="$TZ_VAL" LANGUAGE="${LANG_VAL//-/_}" "$CHROME_BIN" \
  --user-data-dir="$PROFILE_DIR" \
  --proxy-server="$CHROME_PROXY" \
  --host-resolver-rules="MAP * ~NOTFOUND , EXCLUDE ${PROXY_HOST}" \
  --lang="$LANG_VAL" \
  --force-webrtc-ip-handling-policy=disable_non_proxied_udp \
  --disable-quic \
  --no-first-run --no-default-browser-check \
  "${EXTRA_FLAGS[@]}" \
  "$URL" >/dev/null 2>&1 &

echo "Launched isolated browser ($NAME) -> $URL"
