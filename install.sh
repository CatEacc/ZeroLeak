#!/usr/bin/env bash
# ZeroLeak macOS / Linux 一键总控菜单 (CatEacc)
# Usage: bash <(curl -fsSL https://raw.githubusercontent.com/CatEacc/ZeroLeak/main/install.sh)

set -euo pipefail

VERSION="v1.0.1"
RAW_BASE="https://raw.githubusercontent.com/CatEacc/ZeroLeak/main"
BASE_DIR="${HOME}/ZeroLeak"
SANDBOX_DIR="${BASE_DIR}/claude-sandbox"
CLI_SCRIPT="${BASE_DIR}/zeroleak.sh"

ESC="$(printf '\033')"
R="${ESC}[0m"
B="${ESC}[1m"

print_banner() {
    clear 2>/dev/null || true
    echo ""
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
    printf "  %s猫e/acc (CatEacc)%s · ZeroLeak 零泄露 AI 沙箱一键总控 %s%s%s\n" "${B}${ESC}[38;2;57;208;216m" "$R" "${B}${ESC}[38;2;245;197;66m" "$VERSION" "$R"
    printf "  %s──────────────────────────────────────────────────────────%s\n" "${ESC}[38;2;255;94;168m" "$R"
    printf "  %sGitHub:%s  %shttps://github.com/CatEacc/ZeroLeak%s\n" "${ESC}[38;2;121;192;255m" "$R" "${ESC}[38;2;88;166;255m" "$R"
    printf "  %sChannel:%s %shttps://t.me/CatCryptoMaster%s\n" "${ESC}[38;2;121;192;255m" "$R" "${ESC}[38;2;88;166;255m" "$R"
    printf "  %s──────────────────────────────────────────────────────────%s\n\n" "${ESC}[38;2;255;94;168m" "$R"
    echo "  [1] 模式 A：轻量 CLI 体检并启动隔离浏览器 / AI 终端"
    echo "  [2] 模式 B：一键部署/启动 Docker 双容器物理断网锁（免 git clone）"
    echo "  [3] 运行 Docker 断网锁 5 项一键验收（verify.sh）"
    echo "  [4] 升级 Docker 隔离浏览器内核（--update）"
    echo "  [5] 停止 Docker 沙箱（保留登录 Cookie）"
    echo "  [6] 一键多开第 2 套 Docker 沙箱（独立文件夹与端口）"
    echo "  [0] 退出"
    echo ""
}

sync_docker_files() {
    local target="$1"
    mkdir -p "${target}/proxy-gate" "${target}/chromium-policies"
    echo "  正在拉取最新 Docker 断网锁文件到 ${target} ..."
    for rel in docker-compose.yml start.sh verify.sh chromium-policies/managed_policies.json proxy-gate/Dockerfile proxy-gate/entrypoint.sh proxy-gate/vless_to_xray.py; do
        curl -fsSL "${RAW_BASE}/docker/claude-sandbox/${rel}" -o "${target}/${rel}"
    done
    chmod +x "${target}/start.sh" "${target}/verify.sh" "${target}/proxy-gate/entrypoint.sh"
    echo "  [完成] 文件已就绪。"
}

while true; do
    print_banner
    read -r -p "  请选择功能 [0-6]: " choice || break
    case "$choice" in
        1)
            mkdir -p "$BASE_DIR"
            curl -fsSL "${RAW_BASE}/scripts/zeroleak.sh" -o "$CLI_SCRIPT"
            chmod +x "$CLI_SCRIPT"
            read -r -p "  环境名 [默认 claude_main]: " pname
            pname="${pname:-claude_main}"
            read -r -p "  本地代理 [默认 socks5://127.0.0.1:10808]: " pproxy
            pproxy="${pproxy:-socks5://127.0.0.1:10808}"
            read -r -p "  启动模式 browser / terminal / check [默认 browser]: " pmode
            pmode="${pmode:-browser}"
            bash "$CLI_SCRIPT" --name "$pname" --proxy "$pproxy" --mode "$pmode" || true
            read -r -p "  按回车返回菜单..." _
            ;;
        2)
            sync_docker_files "$SANDBOX_DIR"
            bash "${SANDBOX_DIR}/start.sh" || true
            read -r -p "  按回车返回菜单..." _
            ;;
        3)
            [[ -f "${SANDBOX_DIR}/verify.sh" ]] || sync_docker_files "$SANDBOX_DIR"
            bash "${SANDBOX_DIR}/verify.sh" || true
            read -r -p "  按回车返回菜单..." _
            ;;
        4)
            [[ -f "${SANDBOX_DIR}/start.sh" ]] || sync_docker_files "$SANDBOX_DIR"
            bash "${SANDBOX_DIR}/start.sh" --update || true
            read -r -p "  按回车返回菜单..." _
            ;;
        5)
            if [[ -f "${SANDBOX_DIR}/docker-compose.yml" ]]; then
                (cd "$SANDBOX_DIR" && docker compose down) || true
            else
                echo "  未检测到已部署的 Docker 沙箱目录 (${SANDBOX_DIR})。"
            fi
            read -r -p "  按回车返回菜单..." _
            ;;
        6)
            idx=2
            while [[ -d "${BASE_DIR}/claude-sandbox-${idx}" ]]; do idx=$((idx + 1)); done
            new_dir="${BASE_DIR}/claude-sandbox-${idx}"
            sync_docker_files "$new_dir"
            echo "  已创建独立多开目录：${new_dir}（启动时请选不同端口，例如 $((3000 + idx - 1))）"
            bash "${new_dir}/start.sh" || true
            read -r -p "  按回车返回菜单..." _
            ;;
        0)
            break
            ;;
        *)
            echo "  无效选项，请输入 0-6。"
            sleep 1
            ;;
    esac
done
