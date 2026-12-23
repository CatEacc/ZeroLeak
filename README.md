# 介绍

**Claude / ChatGPT / Codex 零泄露防封隔离沙箱**：专门解决“明明买了干净美国节点甚至真家宽，依然因为浏览器串 Cookie 或代理闪断回退国内 IP 而连坐封号”的问题。

提供轻重双模式：**约 75KB 轻量单文件 EXE（双击即用）** 与 **Docker 双容器物理断网锁（`iptables OUTPUT DROP`，代理掉线 0 字节泄露）**。

![ZeroLeak 双模式零泄露防封工作台与物理断网锁一键验收](docs/zeroleak_preview.png)

# 纯新手 3 步隔离防封（不用懂技术）

### 第 1 步：按需二选一（90% 人选模式 A，高价值主号选模式 B）

| 模式 | 适合谁 | 核心防封机制 | 支持平台 |
| :--- | :--- | :--- | :--- |
| **模式 A：轻量版（约 75KB 单文件 EXE / CLI）** | 日常多号、不想装 Docker | 原生 Chrome 独立 Profile 隔离 + 双库家宽体检 + 代理离线拦截 | Windows (.NET 4.8) / macOS / Linux |
| **模式 B：硬核版（Docker 双容器物理断网锁）** | Claude Max / 高价值主号 / 开发者 | 内置 Xray-core + `iptables OUTPUT DROP` 网卡级断网锁，代理闪断 **0 字节回退直连** | Windows / macOS / Linux (Docker) |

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

### 第 2 步：启动前自动跑 6 项家宽验真，全绿再进号

- 不管选模式 A 还是模式 B，启动前都会自动用 `ip-api.com` + `ipapi.is` 双库交叉验真出口 IP，并自动对齐出口 IANA 时区、英文语言、禁用 WebRTC 非代理 UDP 与沙箱 IPv6。
- 模式 B 启动后，在自己电脑浏览器打开 `http://127.0.0.1:3000` 即可进入完全独立的英文密室浏览器（外面电脑照常国内直连刷微信，互不干扰）。

### 第 3 步：跑一次掐断验收（仅模式 B）确认 0 字节泄露

- Windows 直接双击 `docker/claude-sandbox/verify.bat`（macOS / Linux 运行 `bash verify.sh`），自动验证节点掉线时是否彻底断网、绝不回退国内宽带。

![Docker 双容器物理断网锁实拍：本机打开 127.0.0.1:3000 进入纯净英文隔离环境](docker/claude-sandbox/claude_sandbox_preview.png)

# 核心特点

- **物理级 Kill Switch**：Docker 守门员容器执行 `iptables OUTPUT DROP`，哪怕代理崩溃重启那 1~2 秒也绝对 0 字节回退直连。
- **约 75KB 单文件零侵入**：Windows 轻量版基于原生 .NET 4.8，不装虚拟网卡、不弹 UAC、没有臃肿 Electron 壳子。
- **原生 Chrome 真指纹隔离**：每个账号独立 Profile 目录彻底隔断 Cookie 与本地存储，保留真实硬件指纹不做易风控魔改。
- **隔离 AI CLI 终端**：支持一键拉起带独立环境变量的 `Claude Code` / `Codex CLI` 终端，零全局污染。
- **100% 明文公开构建**：GitHub Actions 自动构建并附带 `SHA256SUMS.txt` 与构建溯源签名（可用 `gh attestation verify ZeroLeak.exe --owner CatEacc` 复核）。

# 文档与在线工具

- **Windows 单文件下载**：[Releases](https://github.com/CatEacc/ZeroLeak/releases)
- **Docker 物理断网锁逐屏保姆教程**：[docker/claude-sandbox/README.md](docker/claude-sandbox/README.md)（含 Docker 装 D 盘不占 C 盘、WSL 开启、实测掐断验证）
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
