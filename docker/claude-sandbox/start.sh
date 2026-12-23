#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")"

UPDATE_BROWSER=0
for arg in "$@"; do
    if [[ "$arg" == "--update" || "$arg" == "-u" ]]; then
        UPDATE_BROWSER=1
    fi
done

if ! command -v docker >/dev/null 2>&1; then
    echo "[ERROR] Docker 未安装，请先安装 Docker Desktop: https://www.docker.com/products/docker-desktop/"
    exit 1
fi
if ! docker info >/dev/null 2>&1; then
    echo "[ERROR] Docker 服务未运行，请先启动 Docker Desktop。"
    exit 1
fi

IMG_CREATED="$(docker image inspect lscr.io/linuxserver/chromium:latest --format '{{.Created}}' 2>/dev/null || true)"
if [[ -n "$IMG_CREATED" && "$UPDATE_BROWSER" -eq 0 ]] && command -v python3 >/dev/null 2>&1; then
    IMG_AGE="$(IMG_CREATED="$IMG_CREATED" python3 - <<'PY' 2>/dev/null || echo -1
import os, datetime
s = os.environ["IMG_CREATED"].strip().replace("Z", "+00:00")
if "." in s:
    head, tail = s.split(".", 1)
    tz = tail[tail.find("+"):] if "+" in tail else (tail[tail.find("-"):] if "-" in tail else "+00:00")
    s = head + tz
dt = datetime.datetime.fromisoformat(s)
print((datetime.datetime.now(datetime.timezone.utc) - dt).days)
PY
)"
    if [[ "$IMG_AGE" -ge 30 ]] 2>/dev/null; then
        echo "[提醒] 浏览器内核镜像已 ${IMG_AGE} 天未更新，建议运行 bash start.sh --update 更新内核。"
    fi
fi

echo "请选择沙箱联网模式："
echo "  [1] 粘贴一条 vless:// 节点链接（强烈推荐！内置 Xray 100% 纯全局走海外）"
echo "  [2] 连接本机代理软件端口（如 v2rayN 10808 / Clash 7890）"
read -rp "请输入模式编号 (回车默认 1): " MODE
MODE="${MODE:-1}"

V_URI=""
P_PORT="10808"
if [[ "$MODE" == "1" ]]; then
    read -rp "请粘贴 vless:// 节点链接: " V_URI
    if [[ "$V_URI" != vless://* ]]; then
        echo "[ERROR] 模式 [1] 仅支持单条 vless:// 节点链接（不支持订阅链接）。"
        exit 1
    fi
else
    echo "[注意] 模式 [2] 会继承宿主机代理软件的分流规则，请务必先切为全局模式；否则强烈建议选模式 [1]！"
    read -rp "请输入本机代理混合端口 (回车默认 10808): " P_PORT
    P_PORT="${P_PORT:-10808}"
fi

read -rp "请输入本地访问网页端口 (回车默认 3000): " UI_PORT
UI_PORT="${UI_PORT:-3000}"
read -rp "请输入隔离容器锁定时区 (回车默认 America/Los_Angeles): " SB_TZ
SB_TZ="${SB_TZ:-America/Los_Angeles}"

SAFE_URI="${V_URI//\'/}"
cat > .env <<EOF
VLESS_URI='${SAFE_URI}'
PROXY_HOST=host.docker.internal
PROXY_PORT=${P_PORT}
SANDBOX_UI_PORT=${UI_PORT}
SANDBOX_TZ=${SB_TZ}
EOF

if [[ "$UPDATE_BROWSER" -eq 1 ]]; then
    echo "[0/2] 正在拉取最新浏览器内核镜像 (claude-box)..."
    if ! docker compose pull claude-box; then
        echo "[提示] 镜像拉取失败，继续使用本地镜像启动..."
    fi
fi

echo "[1/2] 正在启动双容器零泄露沙箱..."
if ! docker compose up -d --build --force-recreate; then
    echo "[ERROR] 启动失败，最近 20 行守门员容器日志："
    docker compose logs --tail 20 proxy-gate 2>/dev/null || true
    exit 1
fi
echo "[2/2] 启动完成！请在浏览器打开: http://127.0.0.1:${UI_PORT}"
