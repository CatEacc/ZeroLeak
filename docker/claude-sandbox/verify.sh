#!/usr/bin/env bash
set -u
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$SCRIPT_DIR" || exit 1

unset COMPOSE_FILE COMPOSE_PROJECT_NAME VLESS_URI PROXY_HOST PROXY_PORT SANDBOX_UI_PORT SANDBOX_TZ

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
printf "  %s猫e/acc (CatEacc)%s · ZeroLeak Docker 双容器物理断网锁一键验收 %sv1.1.4%s\n" "${B}${ESC}[38;2;57;208;216m" "$R" "${B}${ESC}[38;2;245;197;66m" "$R"
printf "  %s──────────────────────────────────────────────────────────%s\n" "${ESC}[38;2;255;94;168m" "$R"
printf "  %sGitHub:%s  %shttps://github.com/CatEacc/ZeroLeak%s\n" "${ESC}[38;2;121;192;255m" "$R" "${ESC}[38;2;88;166;255m" "$R"
printf "  %sChannel:%s %shttps://t.me/CatCryptoMaster%s\n" "${ESC}[38;2;121;192;255m" "$R" "${ESC}[38;2;88;166;255m" "$R"
printf "  %s──────────────────────────────────────────────────────────%s\n\n" "${ESC}[38;2;255;94;168m" "$R"

ALL_OK=1

echo "[1/5] 检查双容器运行状态..."
RUNNING_SVCS=$(docker compose ps --status running --services 2>/dev/null || true)
if printf "%s\n" "$RUNNING_SVCS" | grep -qx "proxy-gate" && printf "%s\n" "$RUNNING_SVCS" | grep -qx "claude-box"; then
    echo "  [通过] 守门员容器 (proxy-gate) 与隔离浏览器 (claude-box) 均运行中"
else
    echo "  [失败] 容器未启动（请先运行 bash start.sh 启动沙箱）"
    ALL_OK=0
fi
echo ""

echo "[2/5] 测试物理断网锁（强行绕过代理直连 1.1.1.1，必须被掐死）..."
docker compose exec -T proxy-gate curl -s --noproxy "*" --max-time 3 https://1.1.1.1 >/dev/null 2>&1
DIRECT_CODE=$?
if [[ "$DIRECT_CODE" -eq 28 || "$DIRECT_CODE" -eq 7 ]]; then
    echo "  [通过] 直连请求已被 iptables OUTPUT DROP 物理掐死 (exit ${DIRECT_CODE}，0 字节泄露)"
else
    echo "  [失败] 直连未被拦截 (exit ${DIRECT_CODE})，请检查守门员日志"
    ALL_OK=0
fi
echo ""

echo "[3/5] 测试内置 DNS 断网锁（直查 127.0.0.11:53，必须被掐死）..."
DNS_OUT=$(docker compose exec -T proxy-gate dig +time=2 +tries=1 @127.0.0.11 example.com +short 2>&1)
DNS_CODE=$?
if [[ "$DNS_CODE" -eq 9 ]] || [[ "$DNS_CODE" -ne 0 && "$DNS_OUT" =~ (timed\ out|no\ servers\ could\ be\ reached|connection\ refused|communications\ error|unreachable|not\ permitted) ]]; then
    echo "  [通过] Docker 内置 DNS 已被 iptables 物理拦截 (0 域名泄露)"
elif [[ "$DNS_CODE" -eq 0 && -n "$DNS_OUT" ]]; then
    echo "  [失败] 检测到内置 DNS 泄露响应: ${DNS_OUT}"
    ALL_OK=0
else
    echo "  [失败] DNS 断网锁探测异常 (exit ${DNS_CODE}): ${DNS_OUT}"
    ALL_OK=0
fi
echo ""

echo "[4/5] 检测沙箱出口 IP 与运营商..."
IPINFO_JSON=$(docker compose exec -T proxy-gate curl -fsS --proxy http://127.0.0.1:10809 --max-time 10 https://ipinfo.io/json 2>/dev/null || true)
if [[ -n "$IPINFO_JSON" ]]; then
    IP_COUNTRY=$(printf '%s' "$IPINFO_JSON" | docker compose exec -T proxy-gate python3 -c 'import sys,json; d=json.load(sys.stdin); print(d.get("country",""))' 2>/dev/null || true)
    IP_SUMMARY=$(printf '%s' "$IPINFO_JSON" | docker compose exec -T proxy-gate python3 -c 'import sys,json; d=json.load(sys.stdin); ip=d.get("ip",""); c=d.get("country",""); o=d.get("org",""); print("{} | 地区：{} | 运营商：{}".format(ip, c, o) if (ip and c) else "")' 2>/dev/null || true)
    if [[ "$IP_COUNTRY" == "CN" ]]; then
        echo "  [失败] 检测到出口落在中国大陆 (${IP_SUMMARY})！模式 [2] 请切全局或改用模式 [1]"
        ALL_OK=0
    elif [[ -n "$IP_SUMMARY" ]]; then
        echo "  [通过] 出口 IP：${IP_SUMMARY}"
    else
        echo "  [失败] 出口返回内容异常，请检查节点链接是否有效"
        ALL_OK=0
    fi
else
    echo "  [失败] 无法通过容器内代理访问海外网络，请检查节点链接是否有效"
    ALL_OK=0
fi
echo ""

echo "[5/5] 检测国内测速站视角（验证国内网站也看不到真实宽带）..."
CN_PROBE=$(docker compose exec -T proxy-gate curl -fsS --proxy http://127.0.0.1:10809 --max-time 10 https://myip.ipip.net 2>/dev/null || true)
if [[ -n "$CN_PROBE" ]]; then
    if [[ "$CN_PROBE" == *"中国"* && "$CN_PROBE" != *"香港"* && "$CN_PROBE" != *"澳门"* && "$CN_PROBE" != *"台湾"* ]]; then
        echo "  [失败] 国内探针命中大陆 IP：${CN_PROBE}（模式 [2] 请将宿主机代理切为全局或改用模式 [1]）"
        ALL_OK=0
    else
        echo "  [通过] ${CN_PROBE}"
    fi
else
    echo "  [提示] 国内探针超时，不影响海外使用"
fi
echo ""

UI_PORT="3000"
if [[ -f "${SCRIPT_DIR}/.env" ]]; then
    PARSED_PORT="$(grep -E '^SANDBOX_UI_PORT=' "${SCRIPT_DIR}/.env" | head -n1 | cut -d= -f2- | tr -d "'\" \r")"
    if [[ "$PARSED_PORT" =~ ^[0-9]+$ ]]; then UI_PORT="$PARSED_PORT"; fi
fi

if [[ "$ALL_OK" -eq 1 ]]; then
    echo "============================================================"
    echo "  全部验收通过！断网锁已生效，打开 http://127.0.0.1:${UI_PORT} 安心使用"
    echo "============================================================"
else
    echo "============================================================"
    echo "  存在未通过项，请先排查上方提示再登录高价值账号"
    echo "============================================================"
    exit 1
fi
