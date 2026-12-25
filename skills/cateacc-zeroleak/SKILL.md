---
name: cateacc-zeroleak
description: >-
  Zero-leak isolated AI sandbox deployment and verification skill using CatEacc/ZeroLeak.
  Use when the user asks an AI agent (Claude Code, Codex, Antigravity, Cursor) to isolate Claude / ChatGPT / Codex sessions against IP leaks, proxy-drop fallbacks, WebRTC/DNS leaks, or macOS Keychain device-key residue using Mode A (108KB Windows EXE/CLI), Mode B (Docker browser with iptables OUTPUT DROP kill-switch), or Mode C (Docker Linux desktop with Chrome + Claude Desktop + Claude Code).
---

# CatEacc ZeroLeak Isolated Sandbox Skill

Use this skill to help the user choose, deploy, and verify an isolated zero-leak environment from `https://github.com/CatEacc/ZeroLeak`.

## Mode Selection Guide

Ask or inspect host RAM and OS before choosing a mode:
- **Mode A (Lightweight, no Docker)**: 108KB Windows `ZeroLeak.exe` (or `zeroleak.ps1` / `zeroleak.sh`). Runs 6 pre-flight checks (`ip-api.com` + `ipapi.is` + `claude.ai/cdn-cgi/trace` + timezone + proxy port), launches isolated Chrome Profile or AI CLI terminal with `NODE_USE_ENV_PROXY=1`.
- **Mode B (Docker Browser + Kill-Switch, port 3000)**: Dual-container (`proxy-gate` Xray + `iptables OUTPUT DROP` blocking direct traffic and Docker DNS `127.0.0.11`). Best for web-only high-value accounts (~1 GB RAM).
- **Mode C (Docker Full Linux Desktop + Kill-Switch, port 3001)**: Same `iptables OUTPUT DROP` kill-switch with XFCE + official Chrome + official Claude Desktop + Node 22 / Claude Code. Recommended for macOS users (eliminates Keychain residue & timezone rebound) and hosts with **16 GB+ RAM**.

## One-Line Control Menu

- **Windows (PowerShell)**:
  ```powershell
  irm https://raw.githubusercontent.com/CatEacc/ZeroLeak/main/install.ps1 | iex
  ```
- **macOS / Linux**:
  ```bash
  bash <(curl -fsSL https://raw.githubusercontent.com/CatEacc/ZeroLeak/main/install.sh)
  ```

## Mandatory Post-Deploy Verification (Mode B / Mode C)

1. Run `docker/claude-sandbox/verify.bat` (Windows) or `bash docker/claude-sandbox/verify.sh` (macOS/Linux).
2. Confirm all 5 checks pass:
   - Both containers running
   - Direct bypass to `1.1.1.1` blocked (0 bytes leaked)
   - Docker internal DNS `127.0.0.11` blocked
   - Exit IP via `ipinfo.io` matches expected residential/proxy IP
   - Domestic perspective check shows no local IP exposure
3. Remind the user never to run `docker compose down -v` unless intentionally wiping login sessions, and when switching Claude accounts on macOS host, delete `Claude Code-device-keys` from Login Keychain.
