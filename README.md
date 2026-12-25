<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/hero-dark.svg">
  <source media="(prefers-color-scheme: light)" srcset="docs/hero-light.svg">
  <img alt="ZeroLeak — Claude / ChatGPT 零泄露防封隔离沙箱" src="docs/hero-dark.svg" width="100%">
</picture>

[![Release](https://img.shields.io/github/v/release/CatEacc/ZeroLeak?style=flat-square&label=Release)](https://github.com/CatEacc/ZeroLeak/releases)
[![CI](https://img.shields.io/github/actions/workflow/status/CatEacc/ZeroLeak/build.yml?branch=main&style=flat-square&label=CI%20Build)](https://github.com/CatEacc/ZeroLeak/actions/workflows/build.yml)
[![License](https://img.shields.io/github/license/CatEacc/ZeroLeak?style=flat-square)](LICENSE)
[![Platform](https://img.shields.io/badge/Platform-Windows%20%7C%20macOS%20%7C%20Linux-555?style=flat-square)](#一键安装与启动无需手动-git-clone)

**Claude / ChatGPT / Codex 零泄露防封隔离沙箱**：专门解决“明明买了干净美国节点甚至真家宽，依然因为浏览器串 Cookie、代理闪断回退国内 IP、macOS 钥匙串残留或终端悄悄直连而连坐封号”的问题。

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/compare-dark.svg">
  <source media="(prefers-color-scheme: light)" srcset="docs/compare-light.svg">
  <img alt="宿主机裸跑 vs ZeroLeak 物理断网锁隔离对比" src="docs/compare-dark.svg" width="100%">
</picture>

提供轻、中、重三档模式：**模式 A（约 108KB 单文件 EXE 免 Docker）**、**模式 B（Docker 双容器轻量纯浏览器物理断网锁）** 与 **模式 C（Docker 全能 Linux 桌面：官方 Chrome + 官方 Claude Desktop + Claude Code 终端，复用同一套 `iptables OUTPUT DROP` 物理断网锁）**。

![ZeroLeak 零泄露 AI 沙箱一键总控菜单与物理断网锁](docs/zeroleak_preview.png)

# 一键安装与启动（无需手动 git clone）

**Windows（打开 PowerShell 粘贴一行即可弹出总控菜单）：**

```powershell
irm https://raw.githubusercontent.com/CatEacc/ZeroLeak/main/install.ps1 | iex
```

**macOS / Linux（打开终端粘贴一行）：**

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/CatEacc/ZeroLeak/main/install.sh)
```

> 菜单内置 `[1]` 模式 A 下载并启动桌面 `ZeroLeak.exe`、`[2]` 模式 B 轻量纯浏览器物理断网锁（端口 3000）、`[3]` 模式 C 全能 Linux 桌面（Chrome + 官方 Claude Desktop + Claude Code，端口 3001，建议 16 GB+ 内存）、`[4]` 5 项掐断验收、`[5]` 升级内核/重建桌面、`[6]` 停止沙箱、`[7]` 一键复制多开、`[8]` 一键同步/恢复 Windows 系统时区。
>
> 仅使用 **模式 A（免 Docker 轻量单文件版）** 且不想敲命令？Windows 也可直接去 [Releases](https://github.com/CatEacc/ZeroLeak/releases) 下载 `ZeroLeak.exe` 到桌面双击即用；如需使用 **模式 B / 模式 C（Docker 物理断网锁）**，请运行上方一行总控命令自动拉取部署。

# 模式怎么选（三档按需选择）

| 模式 | 适合谁 | 核心防封机制 | 资源占用 / 建议配置 |
| :--- | :--- | :--- | :--- |
| **模式 A：轻量单文件（约 108KB EXE / CLI）** | 日常多号、不想装 Docker | 原生 Chrome 独立 Profile 隔离 + 双库家宽体检 + `claude.ai` 实见出口比对 + 一键同步时区 + 代理离线拦截 | 极轻，免 Docker，任意配置即用 |
| **模式 B：Docker 轻量纯浏览器（端口 3000）** | Claude Max / 高价值主力号（网页版） | 内置 Xray-core + `iptables OUTPUT DROP` 网卡级断网锁（含内置 DNS 封死），代理闪断 **0 字节回退直连** | 镜像约 1 GB，内存几百 MB 至 1 GB |
| **模式 C：Docker 全能 Linux 桌面（端口 3001）** | 既要物理断网锁，又要跑官方 Claude Desktop + Claude Code 写代码 | 与模式 B 复用同一套 `proxy-gate` 物理断网锁，内含 XFCE 桌面 + 官方 Chrome + 官方 Linux 版 Claude Desktop + Node 22 / Claude Code 终端 + 独立 `workspace` 挂载 | 镜像约 5-6 GB，首次构建约 5-7 分钟，**建议 16 GB 内存以上电脑使用** |

> 还没买 VPS？自建机房推荐（含 AFF 官网同价）：[搬瓦工 BandwagonHost（优惠码 `BWHCGLUKKB` 立减 6.77%）](https://bandwagonhost.com/aff.php?aff=86554) · [DMIT 美西 / 亚太三网优化](https://www.dmit.io/aff.php?aff=27495)
>
> 需要原生双 ISP 家宽（美国 ATT / Verizon / 台湾 HiNet）或技术支持？联系 [@yuanshenSHBot](https://t.me/yuanshenSHBot)。

### 第 2 步：启动前体检 / 锁网，确认出口无泄露再进号

- **模式 A（轻量版）**：启动前自动执行 6 项体检——用 `ip-api.com` + `ipapi.is` 双库交叉验真出口属性、拉取 `claude.ai/cdn-cgi/trace` 核对 Claude 实际看到的 IP（防止分流分裂或 IPv6 落入机房段）、核对本地系统时区，并在启动浏览器/终端前检查本地代理端口在线状态，同时关闭 QUIC 与非代理 WebRTC UDP。
- **模式 B（Docker 断网锁）**：`proxy-gate` 容器启动时自动下发 `iptables OUTPUT DROP` 规则，只放行目标节点 IP:端口并封死 Docker 内置 DNS（`127.0.0.11`）；启动完成后在本机浏览器打开 `http://127.0.0.1:3000` 即可进入完全独立的英文密室浏览器（外面电脑照常国内直连刷微信，互不干扰）。

### 第 3 步：跑一次掐断验收（仅模式 B）确认 0 字节泄露

- Windows 直接双击 `docker/claude-sandbox/verify.bat`（macOS / Linux 运行 `bash verify.sh`），自动执行 5 项实测：双容器状态、强行绕过代理直连 `1.1.1.1` 必被掐死、内置 DNS `127.0.0.11` 必被拦截、海外 `ipinfo.io` 出口核验、国内 `myip.ipip.net` 视角无泄露。

![Docker 双容器物理断网锁实拍：本机打开 127.0.0.1:3000 进入纯净英文隔离环境](docker/claude-sandbox/claude_sandbox_preview.png)

### 模式 C 实拍：独立全能 Linux 桌面（官方 Chrome + 官方 Claude Desktop + Claude Code）

选择一键总控菜单 **`[3] 模式 C`** 后，启动完成会自动弹出独立无地址栏的 `CatEacc ZeroLeak` 桌面窗口，内置官方 Chrome、官方 Linux 版 Claude Desktop 和配好代理环境变量的 Claude Code 终端，全部共用同一套 `iptables OUTPUT DROP` 物理断网锁：

![模式 C 实拍：官方 Chrome + 官方 Claude for Linux 桌面端 + Claude Code 隔离终端](docker/claude-sandbox/images/mode_c_apps.jpg)

![模式 C 防漏自检实拍：cateacc.github.io/check.html 100/100 满分零泄露](docker/claude-sandbox/images/mode_c_check100.jpg)

# 核心特点

- **物理级 Kill Switch**：Docker 守门员容器执行 `iptables OUTPUT DROP` 并封死内置 DNS `127.0.0.11`，哪怕代理崩溃重启那 1-2 秒也绝对 0 字节回退直连。
- **约 108KB 单文件零侵入**：Windows 轻量版基于原生 .NET 4.8，内置暗夜黑猫盾徽与一键同步/恢复系统时区，不装虚拟网卡、不弹 UAC（仅同步系统时区时按需授权）、没有臃肿 Electron 壳子。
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

实测 Windows 版 Chrome 会忽略 `TZ` 环境变量，始终读取操作系统时区。如果出口 IP 在美国而 Windows 系统时区仍是北京时间，本身就是典型风控信号。直接点击「时区一致性核验」卡片里的 **「一键同步出口时区」**（弹一次 UAC 确认即可），1 秒自动切好并刷新变绿；用完点底部 **「恢复北京时间」** 即可还原。
</details>

<details>
<summary>3. 代理填 socks5h:// 或带账号密码（user:pass@）能用吗？</summary>

- `socks5h://` 会在启动浏览器时自动兼容转换为 Chrome 认可的 `socks5://` 格式，不会报错。
- Chrome 原生命令行不支持在 `--proxy-server` 里写带账号密码的代理；如果你的上游代理需要鉴权，请在本地代理客户端转发一个无认证端口（如 `127.0.0.1:10808`）再填入 ZeroLeak。
</details>

<details>
<summary>4. 模式 A、B、C 到底怎么选？</summary>

- **选模式 A**：日常轻量多开、想双击即用、不想装 Docker Desktop，配合本地代理客户端固定单节点规则使用。
- **选模式 B**：Claude Max / 高价值主力号（主要用网页版），担心代理客户端崩掉或规则切错瞬间回退国内 IP，用轻量双容器物理断网锁彻底兜底。
- **选模式 C**：电脑有 **16 GB 及以上内存**，希望把网页版 Chrome、官方 Linux 版 Claude Desktop 和终端 Claude Code 全部关进同一间物理断网锁 Linux 桌面里使用，且不想暴露宿主机其他盘符（仅挂载独立 `workspace` 目录）。
</details>

<details>
<summary>5. 为什么隔离桌面和浏览器锁死英文界面？能不能汉化，有什么风险？</summary>

- **正常中文聊天完全没问题**：模式 C 已预装 `fonts-noto-cjk` 中文字体，中文对话、代码注释都不会变方块，可以直接输入或粘贴中文。
- **为什么系统语言和浏览器必须锁 `en_US.UTF-8`**：Anthropic 与 Cloudflare 会校验 `Accept-Language`、`navigator.language` 和时区一致性；美国出口 IP 配简体中文系统语言属于高危风控特征，所以容器底层必须锁死英文。
- **如果实在想看中文界面，有哪些取巧方案和对应风险？**
  1. **网页版 Chrome 临时翻译插件（低至中风险，勉强可用）**：在网页端 Chrome 里按需使用翻译扩展将英文按钮翻成中文，但**务必注意风险**：任何第三方浏览器扩展都会增加浏览器指纹唯一性，并可能产生额外 DOM 改写或外部请求；**严禁在登录、验证、绑卡付款页面启用翻译插件**，用完建议关闭。
  2. **绝对不要修改浏览器/系统 `zh-CN` 语言**，也**不要强行解包汉化 Claude Desktop 的 `app.asar` 或开启 CDP 注入补丁**（会破坏签名或触发反自动化风控）。
</details>

<details>
<summary>6. 重启电脑或沙箱后需要重新登录吗？终端窗口怎么顺手缩放？</summary>

- **无需重新登录**：所有登录态（Chrome Cookie、Claude、ChatGPT、官方 Claude Desktop、Claude Code）均存在 Docker 持久化数据卷中，日常停止沙箱或重启电脑都会完整保留（切勿执行带 `-v` 的删卷命令）。
- **XFCE 桌面缩放技巧**：按住 **`Alt` + 鼠标右键** 在终端或任意窗口内拖动即可顺滑调整窗口大小；双击标题栏或点右上角 `+` 最大化；终端内 `Ctrl + Shift + =` / `Ctrl + -` 缩放字号。
</details>

<details>
<summary>7. macOS 用户防封避坑与换号彻底清指纹（必看）</summary>

- **macOS 优先用模式 C（Docker 独立 Linux 桌面）**：在 macOS 宿主机直接跑 Claude 容易踩多个独有坑：
  - **官方 Mac 端休眠重发与刷新锁**：MacBook 合盖休眠唤醒易触发重复重发长请求，以及 `.oauth_refresh.lock` 残留死锁导致连环 401。
  - **系统定位时区回弹**：手动改完时区若忘了关「根据当前位置自动设置时区」和定位服务，连 Wi-Fi 或重启后会自动弹回国内时区。
  - **多代理静默裸连与 UDP 旁路**：多款代理软件或公司 VPN 抢系统代理后，只认系统代理的桌面端会静默裸连；macOS 也不易像 Windows 防火墙那样按进程封死浏览器 UDP/QUIC，`mDNSResponder` 在 TUN `strict-route: false` 时还可能穿透漏国内 DNS。放进模式 C Linux 容器里（`iptables` 物理断网锁 + 写死 `TZ`）可一次绕开。
- **同机换号必清持久设备指纹**：新版 Claude Code 会生成持久 ECDSA P-256 设备密钥并注册远端指纹，单纯执行 `/logout` 不会清除。模式 A 换号建议新建独立环境目录（或删除旧环境里的 `.device-keys.json` 与 `.claude.json`）；模式 C 换号请复制新目录独立运行；如果在 macOS 宿主机跑过 CLI，还需在「钥匙串访问」中手动删掉 `Claude Code-device-keys`（设了 `CLAUDE_CONFIG_DIR` 时带 8 位路径哈希后缀）。
- **严禁安装窃取 Cookie / OAuth 的第三方用量监控插件**（如 CodexBar、OpenUsage、Orca 等菜单栏工具）：Anthropic 在 2026-12-14 更新的条款中已明确禁止第三方应用读取或中继本地 OAuth / Session Token；这类工具还会后台裸发高频轮询请求并与 CLI 抢钥匙串，查额度请只用官方 `/usage` 或网页后台。
- **叠加去广告规则注意放行 KYC 探针**：如果本地代理客户端开启了通用去广告规则（如 `reject.yaml`），务必将 `withpersona.com`、`fpcdn.io`、`fptls.com`、`fpjs.io` 排在拦截规则之前走代理放行，避免触发 Persona 身份验证（KYC）时误杀反欺诈探针导致秒拒。
</details>

<details>
<summary>8. 行为风控红线与遇 401 / 429 掉登录的安全恢复步骤</summary>

- **遇 401 / 429 / 掉登录严禁连点 `/login`**：遇到刷新锁报错、Cloudflare 验证或被踢登出时，反复狂点重登极易直接撞上重放/接管风控。正确顺序为：**彻底关闭所有终端、VS Code 和桌面端 -> 执行 `claude update` 升级到 `v2.1.354` 及以上 -> 若目录存在残留 `.oauth_refresh.lock` 先手动删除 -> 仅重新登录 1 次**。
- **控制同时并发数**：个人正常开发建议同时保持 **1-3 路并发**（不超过 5 路），避免一口气拉大量子代理（subagent）并发轰炸接口，触发类似多人共享或自动化脚本的异常并发拦截。
- **避免 24 小时持续把额度打干**：正常个人偶尔用满 5 小时窗口额度不会直接封号，无需过度焦虑；但新号或刚切换环境时，应避免挂机连轴转把 5 小时和周额度反复顶满 100%（高度类似号池薅羊毛特征）。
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
