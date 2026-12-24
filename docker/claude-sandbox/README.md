# Claude 双容器零泄露隔离沙箱（零基础逐屏保姆教程）

这套方案用来解决一个最让人头疼的封号场景：平时挂着代理测什么都是绿的，但只要电脑休眠唤醒、代理软件闪退或切节点抽风 1 秒钟，后台进程就会顺着家里宽带裸奔出去，直接把中国 IP 和 DNS 漏给 Claude。

这里把环境拆成两个容器：
- **守门员容器（`proxy-gate`）**：内置官方 `Xray-core`，启动时直接用 `iptables` 把所有外网出站封死（`OUTPUT DROP` + 全端口封死 Docker 内置 DNS `127.0.0.11`），只留一条缝给你的海外节点 IP 和端口。
- **隔离工作区（`claude-box`）**：压根没有自己的网卡，强行寄生在守门员后面（`network_mode: "service:proxy-gate"`），关掉 IPv6、锁死美国时区和纯英文系统。提供两档可选：
  - **模式 B（轻量纯浏览器 · 端口 `3000`）**：只有精简 Chromium，镜像约 1 GB，省内存，专供网页版 Claude / ChatGPT。
  - **模式 C（全能 Linux 桌面 · 端口 `3001`）**：完整 Ubuntu XFCE 桌面，内置官方 Google Chrome、官方 Linux 版 Claude Desktop、Node.js 22 + Claude Code 终端与独立 `workspace` 目录，镜像约 5~6 GB，**建议 16 GB 内存以上电脑使用**。

---

## 极速上手：一行命令全自动部署（推荐小白直接用）

**Windows（打开 PowerShell 粘贴回车即可，免装 Git、自动装 Docker 到 D 盘、自动开 WSL2 并弹出独立无地址栏窗口）：**

```powershell
irm https://raw.githubusercontent.com/CatEacc/ZeroLeak/main/install.ps1 | iex
```

**macOS / Linux（打开终端粘贴回车）：**

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/CatEacc/ZeroLeak/main/install.sh)
```

弹出菜单后：
- 选 **`[2]`** 部署/启动 **模式 B（轻量纯浏览器）**；
- 选 **`[3]`** 部署/启动 **模式 C（全能 Linux 桌面）**；
- 选 **`[4]`** 一键跑 5 项物理断网锁验收（`verify.bat` / `verify.sh`）。

> 下面第 1~3 步为手动安装 Docker 与开启 WSL2 的详细参考；如果你用上面的一键命令，脚本会自动检测并替你装好，可直接跳到第 4 步或直接看模式 C 实拍。

![Claude 双容器零泄露沙箱真机实拍](claude_sandbox_preview.png)

---

## 第 1 步：把 Docker Desktop 装到 D 盘（不占 C 盘）

Windows 默认安装会把程序和好几个 G 的虚拟硬盘全塞进 C 盘。按下面这样装，全部放 D 盘：

1. 按 `Win + X`，选 **终端(管理员)** 或 **Windows PowerShell(管理员)**。
2. 复制下面整行命令粘贴进去回车（微软官方 `winget` 会直接从 `desktop.docker.com` 拉正版安装包并校验哈希）：

```powershell
winget install -e --id Docker.DockerDesktop --custom "install --accept-license --installation-dir=D:\Docker\Program --wsl-default-data-root=D:\Docker\Data"
```

> 只有 C 盘的笔记本直接跑默认命令即可：`winget install -e --id Docker.DockerDesktop`

看到红框里显示官方域名和「已成功安装」就完成了：

![第 1 步：管理员终端一键把 Docker Desktop 装到 D 盘实拍](images/step1_docker_install.png)

macOS 用户直接去官网下载安装包即可：https://www.docker.com/products/docker-desktop/

---

## 第 2 步：开启 Windows 虚拟机开关与 WSL

首次装 Docker 的 Windows 电脑，如果直接打开会提示缺少 `Virtual Machine Platform` 或 `WSL 需要更新`。直接在刚才那个**管理员 PowerShell** 窗口粘贴这两行回车：

```powershell
Enable-WindowsOptionalFeature -Online -FeatureName VirtualMachinePlatform -NoRestart
Enable-WindowsOptionalFeature -Online -FeatureName Microsoft-Windows-Subsystem-Linux -NoRestart
```

跑完后**重启一次电脑**。

重启回来打开 Docker Desktop，如果弹出「WSL 需要更新」，再在管理员终端跑一行：

```powershell
wsl --update
```

跑完点界面上蓝色的 **再试一次 / Retry** 按钮，等左下角小图标变成绿色 **引擎运行中 / Engine running** 就行（弹窗让登录 Docker 账号时直接点 Skip 跳过，不用注册）。同时顺手记下右下角的版本号（例如 `v4.103.0`），下一步汉化要用：

![第 2 步：WSL 更新提示与版本号位置红框实拍](images/step2_wsl_and_version.png)

---

## 第 3 步（可选）：Docker Desktop 汉化（建议直接跳过）

全程只需要双击我们提供的中文脚本（`start.bat` / `verify.bat` / `stop.bat`），**根本不用看 Docker Desktop 英文界面**，建议直接跳到第 4 步。

<details>
<summary>如果你实在想把 Docker Desktop 界面改成中文，点此展开（务必核对版本号完全一致）</summary>

使用开源项目 [asxez/DockerDesktop-CN](https://github.com/asxez/DockerDesktop-CN/releases)（覆盖 `.exe` 会破坏官方签名且版本号不一致会导致打不开，请务必先确认版本完全匹配）：

1. 对照上一步记下的右下角版本号（例如 `4.103.0`），去 Releases 页面找到**完全一致的版本**，下载对应系统的汉化压缩包（Windows 选 `app-Windows-x86.zip`）。
2. **完全退出 Docker Desktop**（右下角托盘图标右键 Quit）。
3. 把下载好的压缩包解压到任意文件夹（比如 `D:\Docker\cn_patch\`），里面会有 `Docker Desktop.exe`、`app.asar`、`app.asar.unpacked`。
4. 在**管理员 PowerShell** 里先停止进程再覆盖（如果你装在 C 盘默认路径，把下面的 `D:\Docker\Program` 换成 `C:\Program Files\Docker\Docker`）：

```powershell
Get-Process | Where-Object { $_.ProcessName -match 'Docker' } | Stop-Process -Force -ErrorAction SilentlyContinue
Copy-Item 'D:\Docker\cn_patch\Docker Desktop.exe' 'D:\Docker\Program\frontend\Docker Desktop.exe' -Force
Copy-Item 'D:\Docker\cn_patch\app.asar' 'D:\Docker\Program\frontend\resources\app.asar' -Force
Copy-Item -Recurse 'D:\Docker\cn_patch\app.asar.unpacked\*' 'D:\Docker\Program\frontend\resources\app.asar.unpacked\' -Force
```

5. 重新双击桌面上的 Docker Desktop 即可变成中文（后续升级 Docker 大版本会还原英文）。

</details>

---

## 第 4 步：30 秒一键拉起双容器沙箱

### Windows 用户
1. 下载本仓库（没装 Git 直接在仓库首页点右上角绿色 **`Code` -> `Download ZIP`** 解压），进入 `docker/claude-sandbox/` 目录，双击 **`start.bat`**。
2. 脚本会让你选联网模式：
   - **选 `[1]`（强烈推荐）**：直接粘贴一条你的 `vless://` 节点链接（比如美国原生家宽节点）。容器内置最新版 Xray 100% 纯全局走海外，完全不受你电脑外面 v2rayN / FlClash「国内直连分流」的影响，外面照常刷抖音用微信、甚至关掉代理软件，沙箱里照样稳稳连美国。
   - **选 `[2]`**：接你电脑本机的代理端口（v2rayN 默认 `10808` / FlClash 默认 `7890`；选这个模式前，记得在代理软件里打开 **允许来自局域网的连接 / Allow LAN**，且**必须切为全局模式**，否则命中本机直连分流的流量仍会从家里宽带出去；建议优先直接用模式 `[1]`）。
3. 后面访问端口（默认 `3000`）和时区（默认 `America/Los_Angeles`）直接一路回车就行。
4. 首次启动会拉取镜像，大概半分钟到一分钟，拉完浏览器会自动打开 **`http://127.0.0.1:3000`**，直接出现干净的单标签 `claude.ai/login` 页面。
   - **卡在拉取镜像不动怎么办？** 打开 Docker Desktop -> 右上角齿轮 **Settings** -> **Resources** -> **Proxies** -> 开启 **Manual proxy configuration**，在 HTTP/HTTPS 填入本机代理（例如 `http://127.0.0.1:10808`），点 **Apply & restart** 后重新双击 `start.bat`。

### macOS / Linux 用户
```bash
chmod +x start.sh && ./start.sh
```

平时不用时，Windows 双击 `stop.bat`（Mac/Linux 跑 `docker compose down`）就能停掉省内存。你的 Claude 登录 Cookie 保存在 Docker 命名卷里，下次双击 `start.bat` 秒开免重登。

> **重启提示**：浏览器容器与守门员容器共享同一网络命名空间，**切勿单独重启守门员服务 `proxy-gate`**（否则浏览器容器会处于安全断网状态）；需要重启时请直接双击 `stop.bat` 再双击 `start.bat`（或执行 `docker compose down && docker compose up -d`）一起重建。
>
> **升级浏览器内核**：日常双击 `start.bat` 默认使用本地镜像秒开；想拉取最新 Chromium 内核时，启动后输入 `u` 回车即可（macOS / Linux 运行 `bash start.sh --update`）。本地镜像超过 30 天未更新时，启动脚本会自动黄字提醒；拉取失败时会自动回退本地镜像继续启动。

---

## 第 5 步：一键中文验真（确认 0 泄露）

1. **直接跑一键验收脚本（最省事）**：
   - **Windows**：在 `docker/claude-sandbox/` 目录直接双击 **`verify.bat`**；
   - **macOS / Linux**：运行 `bash verify.sh`。
   - 脚本会自动完成 5 项中文体检：容器在线状态 -> 物理断网锁强行直连 `1.1.1.1` 必须被掐死（`exit 28`）-> Docker 内置 DNS `127.0.0.11` 必须被全端口封死 -> 代理出口 IP/ASN 验真 -> 国内探针同步只显海外节点 IP。
2. **浏览器直观复核**：在沙箱里的浏览器新开标签页访问 `https://cateacc.github.io/check.html`（多出口对比 + IPv6 泄露体检），并可配合 `https://browserleaks.com/webrtc` 与 `https://ipleak.net/` 交叉复核。用模式 `[1]`（内置 Xray）时，海外与国内方向测出来的都只有你那一个美国节点 IP，绝不会出现家里宽带 IP。

> **三条通用防封铁律（无论用模式 A 还是模式 B 都适用）**：
> 1. **规则模式固定单节点**：如果客户端使用规则分流，务必把 `*.anthropic.com`、`*.claude.ai`、`*.claude.com` 及相关风控域固定锁死到同一个家宽节点，绝不要放进自动测速或负载均衡组。
> 2. **网页与 CLI 必须走同一出口**：同一个 Claude 账号的网页端与终端 `Claude Code` 务必走同一条出口 IP；Claude Code 官方仅支持 HTTP 代理（不支持 SOCKS5），如需手动写 `~/.claude/settings.json`，请将 `env.HTTPS_PROXY` 设为 `http://127.0.0.1:10808`（或 Clash `http://127.0.0.1:7897`）。
> 3. **多开注意改端口**：如需在同一台电脑多开多个隔离密室，把整个文件夹复制成新名字即可（Docker Compose 以文件夹名作为项目名，容器与登录缓存卷自动隔离，无需改 `docker-compose.yml`），再给新文件夹选一个不同的本地端口（如 `3001`），避免 3000 端口冲突。
3. **手动单行命令复测物理断网锁（可选，需在 `docker/claude-sandbox/` 目录内执行）**：

```bash
docker compose exec -T proxy-gate curl -s --noproxy '*' --max-time 3 https://1.1.1.1
```

真机实测结果如下（上方红框是物理断网锁直接掐死直连，下方绿框是连国内探针 `myip.ipip.net` 也 100% 只显美国 IP）：

![第 5 步：双容器物理断网锁与 0 泄露真机验收实录](images/step5_verify_zero_leak.png)

---

## 进阶：模式 C 全能隔离 Linux 桌面（Chrome + 官方 Claude Desktop + Claude Code）

如果除了网页版 Claude，你还想在同一套 `iptables` 物理断网锁里直接跑 **Anthropic 官方 Linux 版 Claude Desktop** 和 **Claude Code CLI**，直接运行一键总控菜单选择 **`[3] 模式 C`**（会独立部署到 `ZeroLeak/claude-desktop`，默认端口 `3001`，与模式 B 互不冲突）：

- **硬件与构建说明**：镜像约 5~6 GB，首次构建需拉取 Ubuntu XFCE 底座、官方 Google Chrome、官方 Claude Desktop APT 包及 Node.js 22 / Claude Code，大约耗时 **5~7 分钟**（后续启动秒开），**建议 16 GB 内存以上的电脑使用**。
- **桌面自带 4 个快捷图标**：
  1. `Chrome (Leak Check)`：强制经守门员代理打开 `cateacc.github.io/check.html`，挂载只读企业策略锁死 `en-US` 与 WebRTC。
  2. `Claude Desktop`：官方 Linux 版桌面客户端，强制走 `127.0.0.1:10809` 物理断网锁。
  3. `Claude Code Terminal`：在独立挂载目录 `/config/workspace`（对应宿主机 `claude-desktop/workspace`）打开终端，已自动注入 `HTTP_PROXY`/`HTTPS_PROXY` 与 `NODE_USE_ENV_PROXY=1`，敲 `claude` 即可使用。
  4. `Update Claude`：通过代理一键升级官方 Claude Desktop 与 Claude Code CLI。
- **关于中文显示与英文界面的风险提示**：
  - 容器已预装 `fonts-noto-cjk` 中文字体，**中文聊天、粘贴、看中文文档完全正常无方块**，但操作系统与浏览器底层严格锁死 `en_US.UTF-8`（避免美国 IP + `zh-CN` 语言头触发风控）。
  - 如确需看中文界面，仅建议在网页版 Chrome 中按需使用翻译扩展，但**需知晓风险**：安装扩展会增加浏览器指纹独特性与 DOM 变动特征，**登录、验证、付款页面严禁启用**；同时切勿修改系统/浏览器语言为 `zh-CN`，也切勿解包篡改 Claude Desktop 的 `app.asar` 或开启 CDP 注入汉化补丁。
- **桌面操作与持久化小贴士**：
  - **窗口自由拖大小**：在 XFCE 桌面里直接按住 **`Alt` + 鼠标右键** 在终端或任意窗口内拖动即可顺滑调整大小（比抠细边框方便）；点窗口右上角 **`+`** 或双击标题栏可最大化。
  - **终端字体缩放**：在终端内按 `Ctrl + Shift + =` 放大、`Ctrl + -` 缩小（或菜单栏 `View -> Zoom In / Zoom Out`）。
  - **重启免重登**：Chrome、Claude、ChatGPT、官方 Claude Desktop 和 Claude Code 的登录状态全保存在独立 Docker 持久化数据卷中，日常停止沙箱、重启电脑或重建容器均无需重新登录（只要不手动执行带 `-v` 的删卷命令）。

### 模式 C 真机实拍

1. 启动后自动弹出独立无地址栏桌面窗口，左侧自带 4 个快捷图标与独立 `workspace` 目录，右上角时间已隔离锁死美国时区：

![模式 C 独立 Linux 桌面实拍](images/mode_c_desktop.jpg)

2. 桌面内同时运行官方 Chrome、官方 Linux 版 Claude Desktop（`Claude for Linux`）与配好代理的 Claude Code 隔离终端：

![模式 C 三大核心程序同屏实拍](images/mode_c_apps.jpg)

3. 在隔离桌面 Chrome 内打开 `https://cateacc.github.io/check.html` 实测 **100 / 100 零泄露**（中文渲染清晰无方块，底层语言锁死 `en-US`）：

![模式 C 100 分防漏自检实拍](images/mode_c_check100.jpg)

---

## 进阶：一台电脑多开两个 Claude 账号不串号

1. 把整个 `claude-sandbox` 文件夹复制一份（比如叫 `claude-sandbox-2`）。Docker Compose 会用文件夹名当项目名，两套容器和登录缓存卷自动分开，`docker-compose.yml` 一个字都不用改。
2. 删掉新文件夹里复制过来的 `.env`（或者启动时在提示处输入 `r` 重新配置）。
3. 双击新文件夹里的 `start.bat`，换填另一条独立节点的 `vless://` 链接，把本地访问端口改成 `3001`。
4. 浏览器同时开 `http://127.0.0.1:3000` 和 `http://127.0.0.1:3001`，两套浏览器指纹、Cookie 和网络出口完全隔离。
