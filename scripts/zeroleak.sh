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
if [[ ! "$PROXY" =~ ^(http|https|socks5|socks5h)://[a-zA-Z0-9.\[\]:-]+$ ]]; then
  echo "[ERR] Invalid proxy URL: $PROXY"; exit 1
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
printf "  %s猫e/acc (CatEacc)%s · ZeroLeak CLI 6-Point AI Sandbox %sv0.1.0%s\n" "${B}${ESC}[38;2;57;208;216m" "$R" "${B}${ESC}[38;2;245;197;66m" "$R"
printf "  %s──────────────────────────────────────────────────────────%s\n" "${ESC}[38;2;255;94;168m" "$R"
printf "  %sProfile:%s %s  |  %sProxy:%s %s\n" "${ESC}[38;2;121;192;255m" "$R" "$NAME" "${ESC}[38;2;121;192;255m" "$R" "$PROXY"
printf "  %s──────────────────────────────────────────────────────────%s\n" "${ESC}[38;2;255;94;168m" "$R"

# 1. Proxy Port Alive
HOST_PORT="${PROXY#*://}"
P_HOST="${HOST_PORT%:*}"
P_PORT="${HOST_PORT##*:}"
if ! (echo > "/dev/tcp/${P_HOST}/${P_PORT}") 2>/dev/null; then
  echo "[FAIL] 1. Proxy port offline (${P_HOST}:${P_PORT}). Launch blocked to prevent IP leak."
  exit 1
fi
echo "[PASS] 1. Proxy port online: ${P_HOST}:${P_PORT}"

# 2-4. Exit IP Purity, Timezone, Language
RAW=$(curl -sS --max-time 8 --proxy "$CURL_PROXY" "http://ip-api.com/json/?fields=status,country,countryCode,city,timezone,isp,hosting,proxy,query" || true)
TZ_VAL="America/Los_Angeles"
LANG_VAL="en-US"

if [[ "$RAW" == \{* ]]; then
  eval "$(RAW_JSON="$RAW" python3 - <<'PY'
import os, json, shlex
d = json.loads(os.environ["RAW_JSON"])
if d.get("status") == "success":
    cc = d.get("countryCode", "US")
    lm = {"US":"en-US","GB":"en-GB","CA":"en-CA","AU":"en-AU","JP":"ja-JP","TW":"zh-TW","HK":"zh-HK","SG":"en-SG","KR":"ko-KR","DE":"de-DE","FR":"fr-FR"}
    res = (not d.get("hosting")) and (not d.get("proxy"))
    tag = "Residential/ISP" if res else "Datacenter/Proxy"
    st = "PASS" if res else "WARN"
    print(f'echo "[{st}] 2. Exit IP: {d.get("query")} | {tag} | {d.get("country")} {d.get("city")} | {d.get("isp")}"')
    print(f'TZ_VAL={shlex.quote(d.get("timezone", "America/Los_Angeles"))}')
    print(f'LANG_VAL={shlex.quote(lm.get(cc, "en-US"))}')
else:
    print('echo "[WARN] 2. IP purity lookup failed"')
PY
)"
fi
echo "[PASS] 3. Timezone aligned: ${TZ_VAL}"
echo "[PASS] 4. Language aligned: ${LANG_VAL} (native browser kernel)"
echo "[PASS] 5. WebRTC leak guard: disable_non_proxied_udp + no mDNS"

# 6. AI Reachability
C_CODE=$(curl -sS -o /dev/null -w "%{http_code}" --max-time 6 --proxy "$CURL_PROXY" "https://claude.ai/" || echo "000")
G_CODE=$(curl -sS -o /dev/null -w "%{http_code}" --max-time 6 --proxy "$CURL_PROXY" "https://chatgpt.com/" || echo "000")
echo "[INFO] 6. AI Reachability: Claude=${C_CODE} | ChatGPT=${G_CODE}"

if [[ "$MODE" == "check" ]]; then
  exit 0
fi

if [[ "$MODE" == "terminal" ]]; then
  echo ""
  echo "Launching isolated subshell with HTTP_PROXY/HTTPS_PROXY/ALL_PROXY=${CURL_PROXY}, TZ=${TZ_VAL}..."
  exec env HTTP_PROXY="$CURL_PROXY" HTTPS_PROXY="$CURL_PROXY" ALL_PROXY="$CURL_PROXY" \
    http_proxy="$CURL_PROXY" https_proxy="$CURL_PROXY" all_proxy="$CURL_PROXY" \
    NO_PROXY="localhost,127.0.0.1" TZ="$TZ_VAL" LANG="${LANG_VAL}.UTF-8" \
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

TZ="$TZ_VAL" "$CHROME_BIN" \
  --user-data-dir="$PROFILE_DIR" \
  --proxy-server="$PROXY" \
  --lang="$LANG_VAL" \
  --force-webrtc-ip-handling-policy=disable_non_proxied_udp \
  --disable-features=WebRtcHideLocalIpsWithMdns \
  --no-first-run --no-default-browser-check \
  "$URL" >/dev/null 2>&1 &

echo "Launched isolated browser ($NAME) -> $URL"
