# 介绍

最好用的 Claude / ChatGPT 零泄露隔离沙箱 & 家宽体检工具，70KB 双击即用

# 特点

- 70KB 单文件双击即用 (Windows .NET 4.8)
- 零虚拟网卡驱动、不弹 UAC
- 优先原生 Chrome App 模式，无微软同步弹窗
- 独立浏览器 Profile 目录物理隔离 Cookie / 会话
- 保留真实硬件指纹，不做易风控底层魔改
- 启动前 6 项一键体检防脏 IP 裸登
- 本地代理离线自动拦截防回退直连
- ip-api.com + ipapi.is 双库交叉验真家宽
- 自动按出口 IP 对齐 IANA 时区与语言
- 强制锁定 WebRTC disable_non_proxied_udp 防漏
- 启动前直测 Claude / ChatGPT 官网可达性
- 一键拉起隔离 AI CLI 终端 (零全局污染)
- 附带跨平台零依赖 CLI 脚本 (Windows / macOS / Linux)
- GitHub Actions 公开自动构建 + SHA256SUMS.txt

# 设计理念

设计理念为：**零门槛隔离、启动前验真、轻重分档互补**

大多数普通用户装不动 Docker + WSL，但在同一台电脑切多个 Claude / ChatGPT 账号时，又极易因为 Cookie 串号、中国时区或代理掉线瞬间裸连而被风控。

`ZeroLeak` 负责 90% 日常多号与 CLI 场景的 70KB 开箱即用；若需要网卡级物理断网锁（`iptables OUTPUT DROP`），可进阶搭配 [`vps-ip-check` Docker 双容器沙箱](https://github.com/CatEacc/vps-ip-check/blob/main/docker/claude-sandbox/README.md)。

# 文档

门户与 100 分在线自检：https://cateacc.github.io/check.html

Windows 单文件下载：[Releases](https://github.com/CatEacc/ZeroLeak/releases) · [GitHub Wiki 防封零泄露与家宽验真指南](https://github.com/CatEacc/ZeroLeak/wiki)

原生双 ISP 家宽（美国 ATT / Verizon / 台湾 HiNet，合租/独享按需定制，私信看实测与报价）：https://t.me/yuanshenSHBot

# 安装

Windows 桌面端：直接从 [Releases](https://github.com/CatEacc/ZeroLeak/releases) 下载 `ZeroLeak.exe` 双击运行，或本地 3 秒自行编译：

```powershell
.\build.ps1
.\dist\ZeroLeak.exe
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

# 帮助

```text
CLI 常用模式:

  zeroleak.ps1 -Name <id> -Proxy <url>                 6 项体检并拉起隔离浏览器
  zeroleak.ps1 -Name <id> -Proxy <url> -Mode terminal  仅拉起隔离 AI CLI 终端
  zeroleak.ps1 -Name <id> -Proxy <url> -Mode check     仅执行 6 项体检不启动窗口

  zeroleak.sh --name <id> --proxy <url>                macOS / Linux 体检并启动浏览器
  zeroleak.sh --name <id> --proxy <url> --mode terminal macOS / Linux 启动隔离终端

反馈问题: https://github.com/CatEacc/ZeroLeak/issues
频道 / 群: https://t.me/CatCryptoMaster · https://t.me/loorigroup
```
