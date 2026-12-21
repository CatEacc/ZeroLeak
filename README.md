# 介绍

Claude / ChatGPT / Codex 零泄露防封隔离沙箱，提供 **70KB 轻量单文件 EXE** 与 **Docker 双容器物理断网锁（iptables OUTPUT DROP）** 轻重双模式

# 轻重双模式怎么选

| 模式 | 适合人群 | 核心隔离机制 | 平台支持 |
| :--- | :--- | :--- | :--- |
| **轻量版（70KB 单文件 EXE / CLI）** | 90% 日常多号、不想装 Docker 的用户 | 原生 Chrome 独立 Profile 隔离 + 双库家宽体检 + 代理离线拦截 | Windows (.NET 4.8) / macOS / Linux |
| **硬核版（Docker 双容器物理断网锁）** | Claude Max / 高价值主号 / 开发者 | 内置 Xray-core + `iptables OUTPUT DROP` 网卡级断网锁，代理闪断 **0 字节回退直连** | Windows / macOS / Linux (Docker) |

![Docker 双容器物理断网锁实拍：本机打开 127.0.0.1:3000 进入纯净英文隔离环境](docker/claude-sandbox/claude_sandbox_preview.png)

![ZeroLeak 双模式零泄露防封工作台与物理断网锁一键验收](docs/zeroleak_preview.png)

# 特点

- **轻重双模合一**：日常用 70KB EXE 双击即开，高价值主号用 Docker 物理断网锁兜底
- **物理级 Kill Switch**：Docker 守门员容器执行 `iptables OUTPUT DROP`，节点掉线瞬间断网、绝不回退国内宽带
- **本机互不干扰**：Docker 沙箱只接管密室浏览器，外面电脑照常国内直连刷微信和国内站
- **70KB 单文件免安装**：Windows 版基于原生 .NET 4.8，零虚拟网卡驱动、不弹 UAC、无 Electron 臃肿依赖
- **原生 Chrome 独立隔离**：独立 Profile 目录隔离 Cookie / 会话，保留真实硬件指纹不做易风控魔改
- **启动前 6 项一键体检**：`ip-api.com` + `ipapi.is` 双库交叉验真家宽，自动对齐出口 IANA 时区与语言
- **全链路防泄露**：强制锁定 WebRTC `disable_non_proxied_udp`、关闭沙箱 IPv6、拦截代理离线裸连
- **隔离 AI CLI 终端**：一键拉起独立环境变量的 Claude Code / Codex CLI 终端，零全局污染
- **100% 明文可审计**：GitHub Actions 公开自动构建 + `SHA256SUMS.txt`

# 设计理念

设计理念为：**零门槛隔离、启动前验真、掉线零回退**

很多人买了干净美国节点甚至真家宽，用 Claude / ChatGPT 依然被封，常见原因就两条：同一浏览器多号串 Cookie，或者代理软件崩溃重启那 1~2 秒把国内真实 IP / IPv6 / DNS 漏出去了。

`ZeroLeak` 把轻重两套方案放进同一个仓库：日常多号直接双击 70KB EXE；对封号零容忍的 Claude Max 或开发账号，直接上 `docker/claude-sandbox/` 双容器物理断网锁，把回退国内直连的路从网卡层彻底焊死。

# 文档

门户与 100 分在线自检：https://cateacc.github.io/check.html

Windows 单文件下载：[Releases](https://github.com/CatEacc/ZeroLeak/releases) · [Docker 物理断网锁逐屏保姆教程](docker/claude-sandbox/README.md) · [GitHub Wiki 防封与家宽验真指南](https://github.com/CatEacc/ZeroLeak/wiki)

原生双 ISP 家宽（美国 ATT / Verizon / 台湾 HiNet，合租/独享按需定制，私信看实测与报价）：https://t.me/yuanshenSHBot

# 安装

## 模式 A：70KB 轻量单文件 EXE（Windows 双击即用）

直接从 [Releases](https://github.com/CatEacc/ZeroLeak/releases) 下载 `ZeroLeak.exe`，或 PowerShell 一键下载到桌面：

```powershell
irm https://github.com/CatEacc/ZeroLeak/releases/latest/download/ZeroLeak.exe -OutFile "$HOME\Desktop\ZeroLeak.exe"
```

跨平台零依赖 CLI 脚本：

```powershell
# Windows (PowerShell)
.\scripts\zeroleak.ps1 -Name claude_main -Proxy socks5://127.0.0.1:10808
```

```bash
# macOS / Linux
bash scripts/zeroleak.sh --name claude_main --proxy socks5://127.0.0.1:10808
```

> 还没买 VPS？自建机房推荐（含 AFF 官网同价）：[搬瓦工 BandwagonHost（优惠码 `BWHCGLUKKB` 立减 6.77%）](https://bandwagonhost.com/aff.php?aff=86554) · [DMIT 美西 / 亚太三网优化](https://www.dmit.io/aff.php?aff=27495)

## 模式 B：Docker 双容器物理断网锁（0 字节泄露）

下载仓库（没装 Git 的 Windows 用户直接点右上角绿色 `Code` -> `Download ZIP` 解压）进入 `docker/claude-sandbox/`，粘贴一条 `vless://` 节点链接，30 秒拉起独立英文浏览器密室（本机打开 `http://127.0.0.1:3000`）：

```bash
git clone https://github.com/CatEacc/ZeroLeak.git
cd ZeroLeak/docker/claude-sandbox

# Windows 直接双击 start.bat；macOS / Linux 运行：
bash start.sh
```

完整零基础图文教程（含 Docker 装 D 盘不占 C 盘、WSL 开启、实测掐断验证）：[docker/claude-sandbox/README.md](docker/claude-sandbox/README.md)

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
