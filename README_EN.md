# ZeroLeak

[![Release](https://img.shields.io/github/v/release/CatEacc/ZeroLeak?style=flat-square&label=Release)](https://github.com/CatEacc/ZeroLeak/releases)
[![CI](https://img.shields.io/github/actions/workflow/status/CatEacc/ZeroLeak/build.yml?branch=main&style=flat-square&label=CI%20Build)](https://github.com/CatEacc/ZeroLeak/actions/workflows/build.yml)
[![License](https://img.shields.io/github/license/CatEacc/ZeroLeak?style=flat-square)](LICENSE)

[中文文档](README.md) | **English**

**Zero-Leak Anti-Ban Isolated Sandbox for Claude / ChatGPT / Codex**: Prevents accidental real-IP, DNS, WebRTC, QUIC, timezone, and cross-account cookie leaks (including `__Host-ant_trusted_device`) when proxies crash, switch, or wake from sleep.

## Quick Start (One-Line Menu)

**Windows (PowerShell):**

```powershell
irm https://raw.githubusercontent.com/CatEacc/ZeroLeak/main/install.ps1 | iex
```

**macOS / Linux:**

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/CatEacc/ZeroLeak/main/install.sh)
```

For AI coding agents (Claude Code / Codex / Antigravity):

```bash
npx skills add CatEacc/ZeroLeak
```

Windows users who only need **Mode A (No Docker)** can also download `ZeroLeak.exe` directly from [Releases](https://github.com/CatEacc/ZeroLeak/releases) and double-click to run.

## Three Isolation Modes

> **Risk Note: Prefer `claude.ai` Web over Official Claude Desktop, and Avoid Third-Party Patchers**
> Community reverse-engineering has shown that the official Claude Desktop app (Windows / macOS) ships a native device-check module (`umber-finch`) that queries hardware IDs (`MachineGuid`, TPM keys, BIOS/SMBIOS), local listening TCP ports (including common proxy port `7890`), RDP sessions, and VM / sandbox indicators. Although Anthropic stated the test was toggled off remotely, the binary remains bundled locally and can be re-enabled remotely, whereas standalone `Claude Code CLI` does not include this module. **Do not use third-party injectors or binary patchers to spoof desktop fields**, as tampering checks may trigger bans. For daily protection, **prefer Mode A (native isolated browser for web)** or **Mode B (Docker kill-switch browser)**; use **Mode C** primarily as an isolated kill-switch workspace for `Claude Code CLI`.

| Mode | Best For | Core Protection | Footprint |
| :--- | :--- | :--- | :--- |
| **Mode A: Lightweight EXE / CLI (Recommended)** | Daily main & multi-account web browsing without Docker | ~108 KB single binary, native isolated Chromium profiles (avoids desktop host/proxy probing), 6-point pre-flight exit-IP/WebRTC/timezone check | Minimal, no Docker required |
| **Mode B: Docker Browser (Port 3000)** | High-value Claude Max / zero-tolerance kill-switch web | Dual-container `proxy-gate` (`iptables OUTPUT DROP` kill-switch, IPv6 disabled, Docker DNS `127.0.0.11:53` blocked) + isolated Chromium with enterprise policies (`WebRtcIPHandling`, `QuicAllowed: false`, `BuiltInDnsClientEnabled: false`) | ~1 GB image, < 1 GB RAM |
| **Mode C: Docker Full Desktop (Port 3001)** | Isolated `Claude Code CLI` + Linux browser workspace | Same `proxy-gate` kernel kill-switch + XFCE Linux desktop + official Chrome + `Claude Code` (optional desktop app included; prefer web/CLI for high-value accounts) | ~5-6 GB image, 16 GB+ RAM recommended |

## Key Features

- **Kernel-Level Kill Switch (Modes B & C)**: `claude-box` shares `network_mode: "service:proxy-gate"` with no NIC of its own; `proxy-gate` drops all outbound traffic except the configured proxy/VLESS endpoint, preventing physical-NIC bypasses and fallback leaks.
- **Multi-Instance Isolation**: Each sandbox directory generates its own `COMPOSE_PROJECT_NAME` and dedicated profile volume (`zeroleak_browser_profile` / `zeroleak_desktop_profile`), allowing multiple accounts or Mode B + Mode C to run side-by-side without cookie collisions.
- **One-Click Profile Volume Reset**: Built-in menu option (`[9]` on Windows, `[8]` on macOS/Linux) clears the browser profile volume (including `__Host-ant_trusted_device` and cached state) while preserving your host `./workspace` code directory.
- **Isolated AI CLI Terminal with Official Opt-Out Flags**: Mode A's CLI launcher and Mode C's desktop container automatically inject `NODE_USE_ENV_PROXY=1` along with official telemetry opt-out flags (`DISABLE_TELEMETRY=1`, `DO_NOT_TRACK=1`, `CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC=1`). Note: with `CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC=1` set, Claude Code will not auto-update silently—run your update command manually when upgrading.
- **5-Point Read-Only Verification (`verify.bat` / `verify.sh`)**: Tests container health, direct `1.1.1.1` kill-switch drop, Docker DNS `127.0.0.11:53` timeout, overseas exit IP/country, and domestic probe consistency.

## Related Projects

- [CatEacc/vps-ip-check](https://github.com/CatEacc/vps-ip-check) — Multi-DB IP purity checker (ipinfo / IP2Location / RDAP / ip-api / ipapi.is) & AI platform reachability audit
- [CatEacc/vps-xray-runbook](https://github.com/CatEacc/vps-xray-runbook) — Xray-core & 3x-ui deployment runbook
- [CatEacc/vps-singbox-runbook](https://github.com/CatEacc/vps-singbox-runbook) — sing-box deployment runbook
