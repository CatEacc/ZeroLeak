#!/usr/bin/env bash
# ZeroLeak macOS / Linux 一键总控菜单 (CatEacc)
# Usage: bash <(curl -fsSL https://raw.githubusercontent.com/CatEacc/ZeroLeak/main/install.sh)

set -euo pipefail

VERSION="v1.1.4"
RAW_BASE="https://raw.githubusercontent.com/CatEacc/ZeroLeak/main"
BASE_DIR="${HOME}/ZeroLeak"
SANDBOX_DIR="${BASE_DIR}/claude-sandbox"
DESKTOP_DIR="${BASE_DIR}/claude-desktop"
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
    local c_green="${ESC}[38;5;46m"
    local c_white="${ESC}[1;97m"
    local c_cyan="${ESC}[38;5;51m"
    local c_yellow="${ESC}[38;5;220m"
    local c_pink="${ESC}[38;5;205m"
    local c_orange="${ESC}[38;5;208m"
    local c_sky="${ESC}[38;5;117m"
    local c_dim="${ESC}[38;5;245m"
    printf "  %s请选择部署 / 运维方案：%s\n" "$c_white" "$R"
    printf "  %s[1]%s %s模式 A：轻量 CLI 体检与隔离浏览器 / AI 终端%s %s* 推荐 · 免 Docker%s\n" "$c_green" "$R" "$c_white" "$R" "$c_cyan" "$R"
    printf "  %s[2]%s %s模式 B：Docker 轻量纯浏览器%s %s· 双容器物理断网锁 · 端口 3000 · 省内存%s\n" "$c_green" "$R" "$c_white" "$R" "$c_yellow" "$R"
    printf "  %s[3]%s %s模式 C：Docker 全能 Linux 桌面%s %s· Chrome + 官方 Claude Desktop + Claude Code · 建议 16GB+ 内存%s\n" "$c_green" "$R" "$c_white" "$R" "$c_pink" "$R"
    printf "  %s[4]%s %s运行 Docker 断网锁 5 项一键验收%s %s· verify.sh 只读验真%s\n" "$c_green" "$R" "$c_white" "$R" "$c_cyan" "$R"
    printf "  %s[5]%s %s升级 Docker 隔离内核 / 重建桌面镜像%s %s· --update%s\n" "$c_green" "$R" "$c_white" "$R" "$c_orange" "$R"
    printf "  %s[6]%s %s停止 Docker 沙箱%s %s· 释放内存并保留登录 Cookie%s\n" "$c_green" "$R" "$c_white" "$R" "$c_dim" "$R"
    printf "  %s[7]%s %s一键多开第 2 套 Docker 沙箱%s %s· 独立文件夹与端口不串号%s\n" "$c_green" "$R" "$c_white" "$R" "$c_sky" "$R"
    printf "  %s[8]%s %s封号重生：清空 Docker 浏览器登录卷%s %s· 清除 __Host-ant_trusted_device 防连坐（保留 workspace）%s\n" "$c_green" "$R" "$c_white" "$R" "$c_orange" "$R"
    printf "  %s[0] 退出%s\n\n" "$c_dim" "$R"
}

sync_docker_files() {
    local target="$1"
    local mode="${2:-browser}"
    local stage="${target}.sync_tmp"
    rm -rf "$stage"
    mkdir -p "${stage}/proxy-gate" "${stage}/chromium-policies" "${stage}/assets"
    echo "  正在拉取最新 Docker 断网锁文件到 ${target} ..."
    local files=(
        "start.sh"
        "verify.sh"
        "assets/favicon.ico"
        "assets/icon.png"
        "chromium-policies/managed_policies.json"
        "proxy-gate/Dockerfile"
        "proxy-gate/entrypoint.sh"
        "proxy-gate/vless_to_xray.py"
    )
    local rel
    for rel in "${files[@]}"; do
        if ! curl -fsSL --connect-timeout 10 --max-time 60 "${RAW_BASE}/docker/claude-sandbox/${rel}" -o "${stage}/${rel}.tmp"; then
            rm -rf "$stage"
            echo "  [失败] 拉取 ${rel} 失败，已保留原目录未覆盖，请检查网络连接。"
            return 1
        fi
        mv -f "${stage}/${rel}.tmp" "${stage}/${rel}"
    done
    if [[ "$mode" == "desktop" ]]; then
        mkdir -p "${stage}/desktop"
        if ! curl -fsSL --connect-timeout 10 --max-time 60 "${RAW_BASE}/docker/claude-sandbox/docker-compose.desktop.yml" -o "${stage}/docker-compose.yml.tmp" \
            || ! curl -fsSL --connect-timeout 10 --max-time 60 "${RAW_BASE}/docker/claude-sandbox/desktop/Dockerfile" -o "${stage}/desktop/Dockerfile.tmp" \
            || ! curl -fsSL --connect-timeout 10 --max-time 60 "${RAW_BASE}/docker/claude-sandbox/desktop/init-desktop.sh" -o "${stage}/desktop/init-desktop.sh.tmp"; then
            rm -rf "$stage"
            echo "  [失败] 拉取模式 C 桌面组件失败，已保留原目录未覆盖，请检查网络连接。"
            return 1
        fi
        mv -f "${stage}/docker-compose.yml.tmp" "${stage}/docker-compose.yml"
        mv -f "${stage}/desktop/Dockerfile.tmp" "${stage}/desktop/Dockerfile"
        mv -f "${stage}/desktop/init-desktop.sh.tmp" "${stage}/desktop/init-desktop.sh"
        chmod +x "${stage}/desktop/init-desktop.sh"
    else
        if ! curl -fsSL --connect-timeout 10 --max-time 60 "${RAW_BASE}/docker/claude-sandbox/docker-compose.yml" -o "${stage}/docker-compose.yml.tmp"; then
            rm -rf "$stage"
            echo "  [失败] 拉取 docker-compose.yml 失败，已保留原目录未覆盖，请检查网络连接。"
            return 1
        fi
        mv -f "${stage}/docker-compose.yml.tmp" "${stage}/docker-compose.yml"
    fi
    chmod +x "${stage}/start.sh" "${stage}/verify.sh" "${stage}/proxy-gate/entrypoint.sh"

    mkdir -p "${target}/proxy-gate" "${target}/chromium-policies" "${target}/assets"
    for rel in "${files[@]}" "docker-compose.yml"; do
        mv -f "${stage}/${rel}" "${target}/${rel}"
    done
    if [[ "$mode" == "desktop" ]]; then
        mkdir -p "${target}/desktop" "${target}/workspace"
        mv -f "${stage}/desktop/Dockerfile" "${target}/desktop/Dockerfile"
        mv -f "${stage}/desktop/init-desktop.sh" "${target}/desktop/init-desktop.sh"
    fi
    rm -rf "$stage"
    echo "  [完成] 文件已就绪。"
}

select_deployed_dir() {
    local has_b=0 has_c=0
    [[ -f "${SANDBOX_DIR}/docker-compose.yml" ]] && has_b=1
    [[ -f "${DESKTOP_DIR}/docker-compose.yml" ]] && has_c=1
    if [[ "$has_b" -eq 1 && "$has_c" -eq 1 ]]; then
        echo "  检测到同时部署了模式 B 和模式 C：" >&2
        echo "    1) 模式 B：轻量纯浏览器 (${SANDBOX_DIR})" >&2
        echo "    2) 模式 C：全能 Linux 桌面 (${DESKTOP_DIR})" >&2
        read -r -p "  请输入编号 [默认 1]: " sel
        if [[ "${sel:-1}" == "2" ]]; then
            echo "$DESKTOP_DIR"
        else
            echo "$SANDBOX_DIR"
        fi
    elif [[ "$has_c" -eq 1 ]]; then
        echo "$DESKTOP_DIR"
    else
        echo "$SANDBOX_DIR"
    fi
}

while true; do
    print_banner
    read -r -p "  请选择功能 [0-8]: " choice || break
    case "$choice" in
        1)
            mkdir -p "$BASE_DIR"
            if ! curl -fsSL --connect-timeout 10 --max-time 60 "${RAW_BASE}/scripts/zeroleak.sh" -o "${CLI_SCRIPT}.tmp"; then
                rm -f "${CLI_SCRIPT}.tmp"
                echo "  [失败] 下载 zeroleak.sh 失败，请检查网络连接。"
                read -r -p "  按回车返回菜单..." _
                continue
            fi
            chmod +x "${CLI_SCRIPT}.tmp"
            mv -f "${CLI_SCRIPT}.tmp" "$CLI_SCRIPT"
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
            if sync_docker_files "$SANDBOX_DIR" browser; then
                bash "${SANDBOX_DIR}/start.sh" || true
            fi
            read -r -p "  按回车返回菜单..." _
            ;;
        3)
            if sync_docker_files "$DESKTOP_DIR" desktop; then
                bash "${DESKTOP_DIR}/start.sh" || true
            fi
            read -r -p "  按回车返回菜单..." _
            ;;
        4)
            target_dir="$(select_deployed_dir)"
            _sync_mode="browser"
            [[ "$target_dir" == "$DESKTOP_DIR" || -f "${target_dir}/desktop/Dockerfile" ]] && _sync_mode="desktop"
            if [[ -f "${target_dir}/verify.sh" ]] || sync_docker_files "$target_dir" "$_sync_mode"; then
                bash "${target_dir}/verify.sh" || true
            fi
            read -r -p "  按回车返回菜单..." _
            ;;
        5)
            target_dir="$(select_deployed_dir)"
            _sync_mode="browser"
            [[ "$target_dir" == "$DESKTOP_DIR" || -f "${target_dir}/desktop/Dockerfile" ]] && _sync_mode="desktop"
            if [[ -f "${target_dir}/start.sh" ]] || sync_docker_files "$target_dir" "$_sync_mode"; then
                bash "${target_dir}/start.sh" --update || true
            fi
            read -r -p "  按回车返回菜单..." _
            ;;
        6)
            target_dir="$(select_deployed_dir)"
            if [[ -f "${target_dir}/docker-compose.yml" ]]; then
                (cd "$target_dir" && unset COMPOSE_FILE COMPOSE_PROJECT_NAME VLESS_URI PROXY_HOST PROXY_PORT SANDBOX_UI_PORT SANDBOX_TZ && docker compose down) || true
            else
                echo "  未检测到已部署的 Docker 沙箱目录 (${target_dir})。"
            fi
            read -r -p "  按回车返回菜单..." _
            ;;
        7)
            idx=2
            while [[ -d "${BASE_DIR}/claude-sandbox-${idx}" ]]; do idx=$((idx + 1)); done
            new_dir="${BASE_DIR}/claude-sandbox-${idx}"
            if sync_docker_files "$new_dir" browser; then
                echo "  已创建独立多开目录：${new_dir}（启动时请选不同端口，例如 $((3000 + idx - 1))）"
                bash "${new_dir}/start.sh" || true
            fi
            read -r -p "  按回车返回菜单..." _
            ;;
        8)
            target_dir="$(select_deployed_dir)"
            if [[ -f "${target_dir}/docker-compose.yml" ]]; then
                if grep -q "zeroleak_desktop_profile" "${target_dir}/docker-compose.yml" 2>/dev/null; then
                    echo "  [拦截] 检测到 ${target_dir} 为模式 C（完整 Linux 桌面），其命名卷挂载了整个 /config（含桌面文件与个人配置）。"
                    echo "  为防止误删桌面个人文件，已禁止通过此入口执行整卷清空（docker compose down -v）。"
                    echo "  如需仅清浏览器登录态，请进入桌面后手动清理 Chrome / Chromium 配置目录，或先备份桌面文件后再自行重置卷。"
                    read -r -p "  按回车返回菜单..." _
                    continue
                fi
                echo "  [提示] 将清除 ${target_dir} 的 Docker 浏览器登录卷（含 Cookie / __Host-ant_trusted_device / 缓存），本地 workspace 代码目录完全保留。"
                read -r -p "  确认清空请输 YES 回车（其他键取消）: " confirm
                if [[ "$confirm" == "YES" ]]; then
                    if (cd "$target_dir" && unset COMPOSE_FILE COMPOSE_PROJECT_NAME VLESS_URI PROXY_HOST PROXY_PORT SANDBOX_UI_PORT SANDBOX_TZ && docker compose down -v); then
                        echo "  [完成] 浏览器登录卷已彻底清空，下次启动即为全新零留痕环境。"
                    else
                        echo "  [失败] 清空失败，请确认 Docker 正在运行。"
                    fi
                else
                    echo "  已取消操作。"
                fi
            else
                echo "  未检测到已部署的 Docker 沙箱目录 (${target_dir})。"
            fi
            read -r -p "  按回车返回菜单..." _
            ;;
        0)
            break
            ;;
        *)
            echo "  无效选项，请输入 0-8。"
            sleep 1
            ;;
    esac
done
