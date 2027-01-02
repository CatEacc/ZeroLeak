#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")"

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
printf "  %s猫e/acc (CatEacc)%s · ZeroLeak Docker 双容器物理断网锁一键启动 %sv1.1.4%s\n" "${B}${ESC}[38;2;57;208;216m" "$R" "${B}${ESC}[38;2;245;197;66m" "$R"
printf "  %s──────────────────────────────────────────────────────────%s\n" "${ESC}[38;2;255;94;168m" "$R"
printf "  %sGitHub:%s  %shttps://github.com/CatEacc/ZeroLeak%s\n" "${ESC}[38;2;121;192;255m" "$R" "${ESC}[38;2;88;166;255m" "$R"
printf "  %sChannel:%s %shttps://t.me/CatCryptoMaster%s\n" "${ESC}[38;2;121;192;255m" "$R" "${ESC}[38;2;88;166;255m" "$R"
printf "  %s──────────────────────────────────────────────────────────%s\n\n" "${ESC}[38;2;255;94;168m" "$R"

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

BOTH_COMPOSE=0
if [[ -f "docker-compose.yml" && -f "docker-compose.desktop.yml" ]]; then
    BOTH_COMPOSE=1
fi

EXISTING_CF=""
EXISTING_PORT=""
if [[ -f ".env" ]]; then
    EXISTING_CF="$(grep -E '^COMPOSE_FILE=' .env 2>/dev/null | head -n1 | cut -d= -f2- | tr -d "'\" \r" || true)"
    EXISTING_PORT="$(grep -E '^SANDBOX_UI_PORT=' .env 2>/dev/null | head -n1 | cut -d= -f2- | tr -d "'\" \r" || true)"
fi

prompt_sandbox_tier() {
    local def="${1:-1}"
    echo "请选择要启动的隔离沙箱形态：" >&2
    echo "  [1] 模式 B：轻量纯浏览器 (默认推荐，端口 3000)" >&2
    echo "  [2] 模式 C：全能 Linux 桌面 (端口 3001，建议 16GB+ 内存)" >&2
    local ans="$def"
    if [[ -t 0 ]]; then
        read -rp "请输入编号 (回车默认 ${def}): " ans || ans="$def"
    fi
    ans="${ans:-$def}"
    echo "" >&2
    if [[ "$ans" == "2" ]]; then
        echo "desktop"
    else
        echo "browser"
    fi
}

IS_DESKTOP=0
COMPOSE_FILE_VAL="docker-compose.yml"
TIER_PROMPTED=0

if [[ "$BOTH_COMPOSE" -eq 1 ]]; then
    if [[ "$EXISTING_CF" == "docker-compose.desktop.yml" ]]; then
        IS_DESKTOP=1
        COMPOSE_FILE_VAL="docker-compose.desktop.yml"
    elif [[ "$EXISTING_CF" == "docker-compose.yml" ]]; then
        IS_DESKTOP=0
        COMPOSE_FILE_VAL="docker-compose.yml"
    else
        if [[ "$(prompt_sandbox_tier 1)" == "desktop" ]]; then
            IS_DESKTOP=1
            COMPOSE_FILE_VAL="docker-compose.desktop.yml"
        else
            IS_DESKTOP=0
            COMPOSE_FILE_VAL="docker-compose.yml"
        fi
        TIER_PROMPTED=1
    fi
else
    if [[ -f "desktop/Dockerfile" ]]; then
        IS_DESKTOP=1
    fi
    if [[ -f "docker-compose.yml" ]]; then
        COMPOSE_FILE_VAL="docker-compose.yml"
    else
        COMPOSE_FILE_VAL="docker-compose.desktop.yml"
    fi
fi

DEFAULT_PORT="3000"
BASE_IMG="lscr.io/linuxserver/chromium:latest"
if [[ "$IS_DESKTOP" -eq 1 ]]; then
    DEFAULT_PORT="3001"
    BASE_IMG="lscr.io/linuxserver/webtop:ubuntu-xfce"
fi
UI_PORT="${EXISTING_PORT:-$DEFAULT_PORT}"
[[ "$UI_PORT" =~ ^[0-9]+$ ]] || UI_PORT="$DEFAULT_PORT"

IMG_CREATED="$(docker image inspect "$BASE_IMG" --format '{{.Created}}' 2>/dev/null || true)"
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

REUSE_ENV=0
if [[ -f ".env" ]]; then
    if [[ "$UPDATE_BROWSER" -eq 1 ]]; then
        REUSE_ENV=1
    else
        TIER_LABEL=$([ "$IS_DESKTOP" -eq 1 ] && echo "模式 C 全能桌面" || echo "模式 B 轻量浏览器")
        echo "检测到本目录已有 .env 配置（${TIER_LABEL} | 本地入口端口: ${UI_PORT}）。"
        REUSE_ANS=""
        if [[ -t 0 ]]; then
            read -rp "直接回车秒开，输入 r 重新配置，输入 u 更新内核并启动: " REUSE_ANS || REUSE_ANS=""
        fi
        case "${REUSE_ANS,,}" in
            u) REUSE_ENV=1; UPDATE_BROWSER=1 ;;
            r) REUSE_ENV=0 ;;
            *) REUSE_ENV=1 ;;
        esac
        echo ""
    fi
    if [[ "$REUSE_ENV" -eq 1 && -z "$EXISTING_CF" ]]; then
        (
            umask 077
            {
                printf 'COMPOSE_FILE=%s\n' "$COMPOSE_FILE_VAL"
                grep -v '^COMPOSE_FILE=' .env || true
            } > .env.tmp
            mv -f .env.tmp .env
        )
        chmod 600 .env 2>/dev/null || true
    fi
fi

if [[ "$REUSE_ENV" -eq 0 ]]; then
    if [[ "$BOTH_COMPOSE" -eq 1 && "$TIER_PROMPTED" -eq 0 ]]; then
        DEF_TIER=$([ "$IS_DESKTOP" -eq 1 ] && echo "2" || echo "1")
        if [[ "$(prompt_sandbox_tier "$DEF_TIER")" == "desktop" ]]; then
            IS_DESKTOP=1
            COMPOSE_FILE_VAL="docker-compose.desktop.yml"
            DEFAULT_PORT="3001"
        else
            IS_DESKTOP=0
            COMPOSE_FILE_VAL="docker-compose.yml"
            DEFAULT_PORT="3000"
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

    read -rp "请输入本地访问网页端口 (回车默认 ${DEFAULT_PORT}): " UI_PORT
    UI_PORT="${UI_PORT:-${DEFAULT_PORT}}"
    read -rp "请输入隔离容器锁定时区 (回车默认 America/Los_Angeles): " SB_TZ
    SB_TZ="${SB_TZ:-America/Los_Angeles}"

    DIR_SLUG=$(basename "$PWD" | tr '[:upper:]' '[:lower:]' | sed 's/[^a-z0-9_-]/-/g; s/^-*//; s/-*$//')
    DIR_SLUG="${DIR_SLUG:-sandbox}"
    PATH_HASH=$(printf '%s' "$PWD" | (sha256sum 2>/dev/null || shasum -a 256 2>/dev/null || md5sum 2>/dev/null) | awk '{print substr($1,1,6)}')
    MODE_TAG=$([ "$IS_DESKTOP" -eq 1 ] && echo "c" || echo "b")
    PROJ_NAME="zeroleak-${MODE_TAG}-${DIR_SLUG}${PATH_HASH:+-$PATH_HASH}"

    SAFE_URI="${V_URI//\'/}"
    (
        umask 077
        cat > .env <<EOF
COMPOSE_FILE=${COMPOSE_FILE_VAL}
COMPOSE_PROJECT_NAME=${PROJ_NAME}
VLESS_URI='${SAFE_URI}'
PROXY_HOST=host.docker.internal
PROXY_PORT=${P_PORT}
SANDBOX_UI_PORT=${UI_PORT}
SANDBOX_TZ=${SB_TZ}
EOF
    )
    chmod 600 .env 2>/dev/null || true
fi

if [[ "$IS_DESKTOP" -eq 1 ]]; then
    mkdir -p workspace
fi

unset COMPOSE_FILE COMPOSE_PROJECT_NAME VLESS_URI PROXY_HOST PROXY_PORT SANDBOX_UI_PORT SANDBOX_TZ

if [[ "$UPDATE_BROWSER" -eq 1 ]]; then
    if [[ "$IS_DESKTOP" -eq 1 ]]; then
        echo "[0/2] 正在拉取最新底座并重建全能桌面镜像 (claude-box)..."
        if ! docker compose build --pull claude-box; then
            echo "[提示] 重建失败，继续使用本地镜像启动..."
        fi
    else
        echo "[0/2] 正在拉取最新浏览器内核镜像 (claude-box)..."
        if ! docker compose pull claude-box; then
            echo "[提示] 镜像拉取失败，继续使用本地镜像启动..."
        fi
    fi
fi

if [[ "$IS_DESKTOP" -eq 1 ]]; then
    echo "[提示] 模式 C（全能桌面）首次构建约需 5~7 分钟（镜像约 5~6 GB，建议 16 GB+ 内存），后续启动秒开。"
fi
echo "[1/2] 正在启动双容器零泄露沙箱..."
if ! docker compose up -d --build --force-recreate; then
    echo "[ERROR] 启动失败，最近 20 行守门员容器日志："
    docker compose logs --tail 20 proxy-gate 2>/dev/null || true
    exit 1
fi
echo "[2/2] 启动完成！请在浏览器打开: http://127.0.0.1:${UI_PORT}"
