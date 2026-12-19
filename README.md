<div align="center">

# ZeroLeak

[![Release](https://img.shields.io/github/v/release/CatEacc/ZeroLeak?style=flat-square&color=10b981&label=Release)](https://github.com/CatEacc/ZeroLeak/releases)
[![CI](https://img.shields.io/github/actions/workflow/status/CatEacc/ZeroLeak/build.yml?style=flat-square&label=Build)](https://github.com/CatEacc/ZeroLeak/actions/workflows/build.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-f59e0b?style=flat-square)](LICENSE)
[![Telegram](https://img.shields.io/badge/Telegram-%E7%8C%ABe%2Facc-26A5E4?style=flat-square&logo=telegram&logoColor=white)](https://t.me/CatCryptoMaster)
[![原生家宽咨询](https://img.shields.io/badge/%E5%8E%9F%E7%94%9F%E5%AE%B6%E5%AE%BD%E5%92%A8%E8%AF%A2-%40yuanshenSHBot-10b981?style=flat-square&logo=telegram&logoColor=white)](https://t.me/yuanshenSHBot)

**CatEacc 零泄露 AI 沙箱与家宽体检工作台** — 面向 Claude / ChatGPT / Codex / Gemini 多账号与终端 CLI 的原生浏览器隔离、双库 6 项启动前体检与零驱动轻量工作台。

</div>

---

## 核心特性

1. **一仓双形态（桌面 GUI + 零依赖 CLI 脚本）**
   - **Windows 轻量单文件桌面端（`ZeroLeak.exe`）**：基于系统原生 .NET 4.8 编译，体积仅 **~70 KB**，免安装、零虚拟网卡驱动、不弹 UAC、自带极夜黑曜石托盘与毛玻璃工作台（优先原生 Chrome App 模式，无微软账号同步弹窗）。
   - **零依赖跨端脚本（`scripts/zeroleak.ps1` / `scripts/zeroleak.sh`）**：Windows / macOS / Linux 终端一行命令完成 6 项体检并拉起隔离浏览器或 AI CLI 终端。
2. **启动前 6 项一键体检（防带着脏 IP / 中国时区裸登）**
   - **代理端口存活探测**：本地代理离线自动拦截启动，防止回退直连暴露真实 IP。
   - **双库出口 IP 纯净度校验**：结合 `ip-api.com` + `ipapi.is` 交叉核验 `ASN` 与 `Company` 类型，精准区分双 ISP 原生家宽与机房/代理段，避免单库误判。
   - **IANA 时区自动对齐**：按出口 IP 自动注入对应 `TZ`，覆盖本机系统时区。
   - **语言与原生内核隔离**：物理隔离每个账号的浏览器 Profile 目录（Cookie / LocalStorage 互不串联），保留真实硬件指纹，不做易触发风控的底层 Canvas/WebGL 魔改。
   - **WebRTC 防漏强锁**：强制注入 `--force-webrtc-ip-handling-policy=disable_non_proxied_udp` 并禁用 mDNS 本地 IP 暴露。
   - **AI 官网可达性实测**：启动前直测 `claude.ai` 与 `chatgpt.com` 连通延迟。
3. **浏览器沙箱 + AI CLI 终端双启动**
   - 一键拉起独立 `--user-data-dir` 的原生 Chrome / Brave / Edge。
   - 一键打开仅对当前子进程注入 `HTTP_PROXY` / `HTTPS_PROXY` / `ALL_PROXY` / `TZ` 的隔离终端，直接运行 `claude`、`codex`、`gemini`，零全局污染。
4. **完全透明可审计**
   - MIT 开源协议，GitHub Actions 公开自动构建并附带 `SHA256SUMS.txt`；也可在任意 Windows 10/11 电脑运行 `.\build.ps1` 自行 3 秒编译。

---

## 与 Docker 双容器沙箱怎么选？（轻重两档互补）

| 场景 | 推荐方案 | 特点说明 |
| :--- | :--- | :--- |
| 日常多账号网页登录、Claude Code / Codex / Gemini CLI | **本仓库 `ZeroLeak`** | 70 KB 双击即用、零驱动零安装，解决 90% 的 Cookie 串号、时区/语言穿帮与 WebRTC 泄露 |
| 重度 Claude Max、极高防封要求、需要网卡级物理断网锁 | **[`vps-ip-check` Docker 双容器沙箱](https://github.com/CatEacc/vps-ip-check/blob/main/docker/claude-sandbox/README.md)** | 内置 Xray-core + `iptables OUTPUT DROP` 物理断网锁，代理崩溃 0 字节回退直连 |

---

## 快速使用

### 方式一：Windows 桌面端（推荐）

直接从 [Releases](https://github.com/CatEacc/ZeroLeak/releases) 下载 `ZeroLeak.exe` 双击运行，或拉取源码本地自行编译：

```powershell
.\build.ps1
.\dist\ZeroLeak.exe
```

### 方式二：零依赖命令行脚本

- **Windows (PowerShell)**：

```powershell
# 6 项体检 + 拉起隔离浏览器
.\scripts\zeroleak.ps1 -Name claude_main -Proxy socks5://127.0.0.1:10808

# 仅拉起隔离 AI CLI 终端（claude / codex / gemini）
.\scripts\zeroleak.ps1 -Name claude_main -Proxy http://127.0.0.1:7897 -Mode terminal
```

- **macOS / Linux**：

```bash
bash scripts/zeroleak.sh --name claude_main --proxy socks5://127.0.0.1:10808
bash scripts/zeroleak.sh --name claude_main --proxy http://127.0.0.1:7897 --mode terminal
```

---

## 测出机房 IP 或懒得自己搭中转？原生双 ISP 家宽开箱即用

`ZeroLeak` 解决本地客户端隔离与防穿帮问题；如果出口 IP 本身是万人骑机房段，依然容易触发风控。需要省心稳定的原生住宅出口，可以直接使用作者自营的 **LooriHost 原生双 ISP 住宅家宽**：

- **可选落地**：美国 **ATT / Verizon**、台湾 **HiNet** 纯正双 ISP 原生家宽
- **传输架构**：搭配 **DMIT CN2 GIA** 双线主备中转，晚高峰低丢包；支持小火箭 / Clash / v2rayN 一键导入，附赠四端 AI 防漏分流规则
- **套餐方式**：**合租 / 独享按需定制，私信客服看实测与报价**
- **联系入口**：私信客服 [**`@yuanshenSHBot`**](https://t.me/yuanshenSHBot) ｜ TG 频道 [**`@CatCryptoMaster`**](https://t.me/CatCryptoMaster) ｜ 交流群 [**`@loorigroup`**](https://t.me/loorigroup)

---

## CatEacc 开源生态配套

- 节点与家宽一键部署：[CatEacc/vps-xray-runbook](https://github.com/CatEacc/vps-xray-runbook) / [CatEacc/vps-singbox-runbook](https://github.com/CatEacc/vps-singbox-runbook)
- 6 库出口体检与 Docker 物理断网锁沙箱：[CatEacc/vps-ip-check](https://github.com/CatEacc/vps-ip-check)
- 四端零泄露分流与家宽链式模板：[CatEacc/vps-clash-runbook](https://github.com/CatEacc/vps-clash-runbook)
- 100 分网络防泄漏在线自检：[https://cateacc.github.io/check.html](https://cateacc.github.io/check.html)
