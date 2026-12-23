# ZeroLeak

[![Release](https://img.shields.io/github/v/release/CatEacc/ZeroLeak?style=flat-square&label=Release)](https://github.com/CatEacc/ZeroLeak/releases)
[![CI](https://img.shields.io/github/actions/workflow/status/CatEacc/ZeroLeak/build.yml?branch=main&style=flat-square&label=CI%20Build)](https://github.com/CatEacc/ZeroLeak/actions/workflows/build.yml)
[![License](https://img.shields.io/github/license/CatEacc/ZeroLeak?style=flat-square)](LICENSE)
[![Platform](https://img.shields.io/badge/Platform-Windows%20%7C%20macOS%20%7C%20Linux-555?style=flat-square)](#纯新手-3-步隔离防封不用懂技术)

**Claude / ChatGPT / Codex 零泄露防封隔离沙箱**：专门解决“明明买了干净美国节点甚至真家宽，依然因为浏览器串 Cookie、代理闪断回退国内 IP 或终端悄悄直连而连坐封号”的问题。

提供轻重双模式：**约 75KB 轻量单文件 EXE（双击即用）** 与 **Docker 双容器物理断网锁（`iptables OUTPUT DROP`，代理掉线 0 字节泄露）**。

![ZeroLeak 双模式零泄露防封工作台与物理断网锁一键验收](docs/zeroleak_preview.png)

# 纯新手 3 步隔离防封（不用懂技术）

### 第 1 步：按需二选一（90% 人选模式 A，高价值主号选模式 B）

| 模式 | 适合谁 | 核心防封机制 | 支持平台 |
| :--- | :--- | :--- | :--- |
| **模式 A：轻量版（约 75KB 单文件 EXE / CLI）** | 日常多号、不想装 Docker | 原生 Chrome 独立 Profile 隔离 + 双库家宽体检 + `claude.ai` 实见出口比对 + 代理离线拦截 | Windows (.NET 4.8) / macOS / Linux |
| **模式 B：硬核版（Docker 双容器物理断网锁）** | Claude Max / 高价值主号 / 开发者 | 内置 Xray-core + `iptables OUTPUT DROP` 网卡级断网锁（含内置 DNS 封死），代理闪断 **0 字节回退直连** | Windows / macOS / Linux (Docker) |

**模式 A（Windows 免安装，直接下载约 75KB 的 `ZeroLeak.exe` 到桌面双击即用）：**

直接去 [Releases](https://github.com/CatEacc/ZeroLeak/releases) 下载 `ZeroLeak.exe`，或在 PowerShell 粘贴下面一行自动下到桌面：

```powershell
irm https://github.com/CatEacc/ZeroLeak/releases/latest/download/ZeroLeak.exe -OutFile "$HOME\Desktop\ZeroLeak.exe"
```

macOS / Linux 无依赖 CLI 用法：

```bash
bash scripts/zeroleak.sh --name claude_main --proxy socks5://127.0.0.1:10808
```

**模式 B（Docker 双容器物理断网锁，粘贴一条 `vless://` 30 秒拉起隔离密室）：**

```bash
git clone https://github.com/CatEacc/ZeroLeak.git
cd ZeroLeak/docker/claude-sandbox

# Windows 直接双击 start.bat；macOS / Linux 运行：
bash start.sh
```

> 还没买 VPS？自建机房推荐（含 AFF 官网同价）：[搬瓦工 BandwagonHost（优惠码 `BWHCGLUKKB` 立减 6.77%）](https://bandwagonhost.com/aff.php?aff=86554) · [DMIT 美西 / 亚太三网优化](https://www.dmit.io/aff.php?aff=27495)
>
> 需要原生双 ISP 家宽（美国 ATT / Verizon / 台湾 HiNet）或技术支持？联系 [@yuanshenSHBot](https://t.me/yuanshenSHBot)。

### 第 2 步：启动前体检 / 锁网，确认出口无泄露再进号

- **模式 A（轻量版）**：启动前自动执行 6 项体检——用 `ip-api.com` + `ipapi.is` 双库交叉验真出口属性、拉取 `claude.ai/cdn-cgi/trace` 核对 Claude 实际看到的 IP（防止分流分裂或 IPv6 落入机房段）、核对本地系统时区，并在启动浏览器/终端前检查本地代理端口在线状态，同时关闭 QUIC 与非代理 WebRTC UDP。
- **模式 B（Docker 断网锁）**：`proxy-gate` 容器启动时自动下发 `iptables OUTPUT DROP` 规则，只放行目标节点 IP:端口并封死 Docker 内置 DNS（`127.0.0.11`）；启动完成后在本机浏览器打开 `http://127.0.0.1:3000` 即可进入完全独立的英文密室浏览器（外面电脑照常国内直连刷微信，互不干扰）。

### 第 3 步：跑一次掐断验收（仅模式 B）确认 0 字节泄露

- Windows 直接双击 `docker/claude-sandbox/verify.bat`（macOS / Linux 运行 `bash verify.sh`），自动执行 5 项实测：双容器状态、强行绕过代理直连 `1.1.1.1` 必被掐死、内置 DNS `127.0.0.11` 必被拦截、海外 `ipinfo.io` 出口核验、国内 `myip.ipip.net` 视角无泄露。

![Docker 双容器物理断网锁实拍：本机打开 127.0.0.1:3000 进入纯净英文隔离环境](docker/claude-sandbox/claude_sandbox_preview.png)

# 核心特点

- **物理级 Kill Switch**：Docker 守门员容器执行 `iptables OUTPUT DROP` 并封死内置 DNS `127.0.0.11`，哪怕代理崩溃重启那 1~2 秒也绝对 0 字节回退直连。
- **约 75KB 单文件零侵入**：Windows 轻量版基于原生 .NET 4.8，不装虚拟网卡、不弹 UAC、没有臃肿 Electron 壳子。
- **Claude 实见出口比对**：体检阶段直接比对 `claude.ai/cdn-cgi/trace` 与常规查询 IP，一眼揪出“分流分裂”和“IPv4 是家宽但 IPv6 走了机房段”的隐蔽风控坑。
- **原生 Chrome 真指纹隔离**：每个账号独立 Profile 目录彻底隔断 Cookie 与本地存储，保留真实硬件指纹不做易风控魔改。
- **隔离 AI CLI 终端（防 Claude Code 静默直连）**：一键拉起独立环境变量的 `Claude Code` / `Codex CLI` 终端，自动切换 HTTP 代理并注入 `NODE_USE_ENV_PROXY=1`，避免用 SOCKS5 时悄悄直连。
- **Docker 一键多开与内核保鲜**：多开只需复制整个 `claude-sandbox` 文件夹换端口，容器与登录卷自动隔离；日常回车秒开，输入 `u`（Mac/Linux 加 `--update`）即可拉取最新 Chromium 内核，超过 30 天未更新自动提醒。
- **100% 明文公开构建**：GitHub Actions 自动构建并附带 `SHA256SUMS.txt` 与构建溯源签名（可用 `gh attestation verify ZeroLeak.exe --owner CatEacc` 复核）。

# 常见问题 (FAQ)

<details>
<summary>1. Windows 下载 ZeroLeak.exe 弹 SmartScreen 蓝屏提示怎么办？</summary>

个人开源工具没有购买每年数千元的商业代码签名证书，新版本刚发布时 Windows Defender SmartScreen 会弹未知发布者提示。你可以用以下任意一种方式自行验真：
- 比对 Release 附带的 `SHA256SUMS.txt`；
- 运行 `gh attestation verify ZeroLeak.exe --owner CatEacc` 验证 GitHub Actions 官方构建溯源；
- 直接克隆源码，在本地用 Windows 自带 `.NET 4.8` 编译器运行 `powershell -ExecutionPolicy Bypass -File build.ps1` 一键自编译。
</details>

<details>
<summary>2. 为什么 Windows 模式 A 里“系统时区”显示黄色 WARN？</summary>

实测 Windows 版 Chrome 会忽略 `TZ` 环境变量，始终读取操作系统时区。如果出口 IP 在美国而 Windows 系统时区仍是北京时间，本身就是典型风控信号。按提示把 Windows 系统时区切到出口对应时区后，直接点“重新体检”即可变绿。
</details>

<details>
<summary>3. 代理填 socks5h:// 或带账号密码（user:pass@）能用吗？</summary>

- `socks5h://` 会在启动浏览器时自动兼容转换为 Chrome 认可的 `socks5://` 格式，不会报错。
- Chrome 原生命令行不支持在 `--proxy-server` 里写带账号密码的代理；如果你的上游代理需要鉴权，请在本地代理客户端转发一个无认证端口（如 `127.0.0.1:10808`）再填入 ZeroLeak。
</details>

<details>
<summary>4. 模式 A 和模式 B 到底怎么选？</summary>

- **选模式 A**：日常轻量多开、想双击即用、不想装 Docker Desktop，配合本地代理客户端固定单节点规则使用。
- **选模式 B**：Claude Max / 高价值主力号 / 担心代理客户端崩掉或规则切错瞬间回退国内 IP，用 Docker 物理断网锁彻底兜底。
</details>

# 文档与在线工具

- **Windows 单文件下载**：[Releases](https://github.com/CatEacc/ZeroLeak/releases)
- **Docker 物理断网锁逐屏保姆教程**：[docker/claude-sandbox/README.md](docker/claude-sandbox/README.md)（含 Docker 装 D 盘不占 C 盘、WSL 开启、实测掐断验证与多开步骤）
- **防封与家宽验真百科**：[GitHub Wiki](https://github.com/CatEacc/ZeroLeak/wiki)
- **100 分在线防漏自检 & 第三方交叉复核**：[cateacc.github.io/check.html](https://cateacc.github.io/check.html) · [browserleaks.com/webrtc](https://browserleaks.com/webrtc) · [ipleak.net](https://ipleak.net/) · [开源总门户](https://cateacc.github.io/)

# 帮助

```text
CLI 常用模式:

  zeroleak.ps1 -Name <id> -Proxy <url>                  6 项体检并拉起隔离浏览器
  zeroleak.ps1 -Name <id> -Proxy <url> -Mode terminal   仅拉起隔离 AI CLI 终端
  zeroleak.ps1 -Name <id> -Proxy <url> -Mode check      仅执行 6 项体检不启动窗口

  zeroleak.sh --name <id> --proxy <url>                 macOS / Linux 体检并启动浏览器
  zeroleak.sh --name <id> --proxy <url> --mode terminal macOS / Linux 启动隔离终端

Docker 双容器物理断网锁:
  Windows:       双击 docker/claude-sandbox/start.bat (验证双击 verify.bat，停止双击 stop.bat)
  macOS / Linux: bash docker/claude-sandbox/start.sh (验证运行 bash docker/claude-sandbox/verify.sh)

反馈问题: https://github.com/CatEacc/ZeroLeak/issues
频道 / 群: https://t.me/CatCryptoMaster · https://t.me/loorigroup
```
