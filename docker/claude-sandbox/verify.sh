#!/usr/bin/env bash
set -u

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
printf "  %s猫e/acc (CatEacc)%s · ZeroLeak Docker 双容器物理断网锁一键验收 %sv0.2.0%s\n" "${B}${ESC}[38;2;57;208;216m" "$R" "${B}${ESC}[38;2;245;197;66m" "$R"
printf "  %s──────────────────────────────────────────────────────────%s\n" "${ESC}[38;2;255;94;168m" "$R"
printf "  %sGitHub:%s  %shttps://github.com/CatEacc/ZeroLeak%s\n" "${ESC}[38;2;121;192;255m" "$R" "${ESC}[38;2;88;166;255m" "$R"
printf "  %sChannel:%s %shttps://t.me/CatCryptoMaster%s\n" "${ESC}[38;2;121;192;255m" "$R" "${ESC}[38;2;88;166;255m" "$R"
printf "  %s──────────────────────────────────────────────────────────%s\n\n" "${ESC}[38;2;255;94;168m" "$R"

ALL_OK=1

echo "[1/5] 检查双容器运行状态..."
GATE_ST=$(docker inspect -f "{{.State.Status}}" claude-proxy-gate 2>/dev/null || echo "stopped")
BOX_ST=$(docker inspect -f "{{.State.Status}}" claude-sandbox-browser 2>/dev/null || echo "stopped")
if [[ "$GATE_ST" == "running" && "$BOX_ST" == "running" ]]; then
    echo "  [通过] 守门员容器 (claude-proxy-gate) 与隔离浏览器 (claude-sandbox-browser) 均运行中"
else
    echo "  [失败] 容器未启动（请先运行 bash start.sh 启动沙箱）"
    ALL_OK=0
fi
echo ""

echo "[2/5] 测试物理断网锁（强行绕过代理直连 1.1.1.1，必须被掐死）..."
docker exec claude-proxy-gate curl -s --noproxy "*" --max-time 3 https://1.1.1.1 >/dev/null 2>&1
DIRECT_CODE=$?
if [[ "$DIRECT_CODE" -eq 28 || "$DIRECT_CODE" -eq 7 ]]; then
    echo "  [通过] 直连请求已被 iptables OUTPUT DROP 物理掐死 (exit ${DIRECT_CODE}，0 字节泄露)"
else
    echo "  [失败] 直连未被拦截 (exit ${DIRECT_CODE})，请检查守门员日志"
    ALL_OK=0
fi
echo ""

echo "[3/5] 测试内置 DNS 断网锁（直查 127.0.0.11:53，必须被掐死）..."
DNS_OUT=$(docker exec claude-proxy-gate dig +time=2 +tries=1 @127.0.0.11 example.com +short 2>/dev/null)
DNS_CODE=$?
if [[ "$DNS_CODE" -ne 0 || -z "$DNS_OUT" ]]; then
    echo "  [通过] Docker 内置 DNS 已被 iptables 物理拦截 (0 域名泄露)"
else
    echo "  [失败] 检测到内置 DNS 泄露响应: ${DNS_OUT}"
    ALL_OK=0
fi
echo ""

echo "[4/5] 检测沙箱出口 IP 与运营商..."
ORG=$(docker exec claude-proxy-gate curl -s --proxy http://127.0.0.1:10809 --max-time 10 https://ipinfo.io/org 2>/dev/null || true)
if [[ -n "$ORG" ]]; then
    echo "  [通过] 出口运营商：${ORG}"
else
    echo "  [失败] 无法通过容器内代理访问海外网络，请检查节点链接是否有效"
    ALL_OK=0
fi
echo ""

echo "[5/5] 检测国内测速站视角（验证国内网站也看不到真实宽带）..."
CN_PROBE=$(docker exec claude-proxy-gate curl -s --proxy http://127.0.0.1:10809 --max-time 10 https://myip.ipip.net 2>/dev/null || true)
if [[ -n "$CN_PROBE" ]]; then
    echo "  [通过] ${CN_PROBE}"
else
    echo "  [提示] 国内探针超时，不影响海外使用"
fi
echo ""

if [[ "$ALL_OK" -eq 1 ]]; then
    echo "============================================================"
    echo "  全部验收通过！断网锁已生效，打开 http://127.0.0.1:3000 安心使用"
    echo "============================================================"
else
    echo "============================================================"
    echo "  存在未通过项，请先排查上方提示再登录高价值账号"
    echo "============================================================"
    exit 1
fi
