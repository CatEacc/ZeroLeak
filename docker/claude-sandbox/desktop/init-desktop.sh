#!/usr/bin/env bash
set -euo pipefail

# Global shell proxy env so every terminal & Claude Code session uses proxy-gate
cat > /etc/profile.d/zeroleak-proxy.sh <<'EOF'
export HTTP_PROXY="http://127.0.0.1:10809"
export HTTPS_PROXY="http://127.0.0.1:10809"
export http_proxy="http://127.0.0.1:10809"
export https_proxy="http://127.0.0.1:10809"
export NO_PROXY="localhost,127.0.0.1"
export no_proxy="localhost,127.0.0.1"
export NODE_USE_ENV_PROXY=1
export DISABLE_TELEMETRY=1
export DO_NOT_TRACK=1
export CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC=1
EOF
chmod 644 /etc/profile.d/zeroleak-proxy.sh

# Wrapper: Chrome with forced proxy-gate + WebRTC/QUIC lock
cat > /usr/local/bin/zeroleak-chrome <<'EOF'
#!/usr/bin/env bash
export HTTP_PROXY="http://127.0.0.1:10809"
export HTTPS_PROXY="http://127.0.0.1:10809"
export NO_PROXY="localhost,127.0.0.1"
export no_proxy="localhost,127.0.0.1"
BIN="$(command -v google-chrome-stable || command -v chromium-browser || command -v chromium)"
TARGET="${1:-https://cateacc.github.io/check.html}"
exec "$BIN" \
  --proxy-server="http://127.0.0.1:10809" \
  --host-resolver-rules="MAP * ~NOTFOUND , EXCLUDE 127.0.0.1 , EXCLUDE localhost" \
  --force-webrtc-ip-handling-policy=disable_non_proxied_udp \
  --disable-quic \
  --no-first-run \
  --no-default-browser-check \
  "$TARGET"
EOF
chmod +x /usr/local/bin/zeroleak-chrome

# Wrapper: Official Claude Desktop through proxy-gate
cat > /usr/local/bin/zeroleak-claude-desktop <<'EOF'
#!/usr/bin/env bash
export HTTP_PROXY="http://127.0.0.1:10809"
export HTTPS_PROXY="http://127.0.0.1:10809"
export NO_PROXY="localhost,127.0.0.1"
export NODE_USE_ENV_PROXY=1
exec /usr/bin/claude-desktop \
  --proxy-server="http://127.0.0.1:10809" \
  --no-sandbox \
  "$@"
EOF
chmod +x /usr/local/bin/zeroleak-claude-desktop

# Wrapper: Claude Code terminal inside /config/workspace
cat > /usr/local/bin/zeroleak-claude-code <<'EOF'
#!/usr/bin/env bash
mkdir -p /config/workspace
exec xfce4-terminal --working-directory=/config/workspace --title="Claude Code (ZeroLeak Proxy Active)" -e 'bash -lc "source /etc/profile.d/zeroleak-proxy.sh; echo \"[ZeroLeak] Proxy: $HTTPS_PROXY | NODE_USE_ENV_PROXY=$NODE_USE_ENV_PROXY\"; echo \"[ZeroLeak] Type: claude  to launch Claude Code CLI\"; echo; exec bash"'
EOF
chmod +x /usr/local/bin/zeroleak-claude-code

# Wrapper: Update official Claude Desktop & Claude Code CLI through proxy-gate
cat > /usr/local/bin/zeroleak-update-claude <<'EOF'
#!/usr/bin/env bash
exec xfce4-terminal --title="Update Claude Desktop & Claude Code" -e 'bash -lc "source /etc/profile.d/zeroleak-proxy.sh; echo \"[ZeroLeak] Updating Claude Desktop (official APT) and Claude Code CLI...\"; rc=0; sudo -E apt-get update && sudo -E apt-get install --only-upgrade -y claude-desktop && sudo -E npm install -g @anthropic-ai/claude-code@latest || rc=\$?; echo; if [ \"\$rc\" -eq 0 ]; then read -rp \"Done. Press Enter to close...\" _; else read -rp \"Update failed (exit \$rc). Press Enter to close...\" _; fi; exit \"\$rc\""'
EOF
chmod +x /usr/local/bin/zeroleak-update-claude

# Ensure Desktop & Workspace directories exist
mkdir -p /config/Desktop /config/workspace

cat > /config/Desktop/Chrome-Check.desktop <<'EOF'
[Desktop Entry]
Version=1.0
Type=Application
Name=Chrome (Leak Check)
Comment=Launch Chrome via ZeroLeak Kill-Switch Proxy
Exec=/usr/local/bin/zeroleak-chrome https://cateacc.github.io/check.html
Icon=google-chrome
Terminal=false
EOF

cat > /config/Desktop/Claude-Desktop.desktop <<'EOF'
[Desktop Entry]
Version=1.0
Type=Application
Name=Claude Desktop
Comment=Official Anthropic Claude Desktop via ZeroLeak Proxy
Exec=/usr/local/bin/zeroleak-claude-desktop
Icon=claude-desktop
Terminal=false
EOF

cat > /config/Desktop/Claude-Code.desktop <<'EOF'
[Desktop Entry]
Version=1.0
Type=Application
Name=Claude Code Terminal
Comment=Launch Claude Code CLI in /config/workspace
Exec=/usr/local/bin/zeroleak-claude-code
Icon=utilities-terminal
Terminal=false
EOF

cat > /config/Desktop/Update-Claude.desktop <<'EOF'
[Desktop Entry]
Version=1.0
Type=Application
Name=Update Claude
Comment=Update Official Claude Desktop & Claude Code CLI
Exec=/usr/local/bin/zeroleak-update-claude
Icon=system-software-update
Terminal=false
EOF

# Clean stale Chrome/Chromium SingletonLock after container recreate
rm -f /config/.config/google-chrome/Singleton* /config/.config/chromium/Singleton*

ZEROLEAK_DESKTOPS=(
  "/config/Desktop/Chrome-Check.desktop"
  "/config/Desktop/Claude-Desktop.desktop"
  "/config/Desktop/Claude-Code.desktop"
  "/config/Desktop/Update-Claude.desktop"
)
chmod 755 "${ZEROLEAK_DESKTOPS[@]}"
chown -R abc:abc /config/Desktop

# Autostart helper: once XFCE session + gvfs are up, trust only ZeroLeak's own launchers
cat > /usr/local/bin/zeroleak-trust-desktop <<'EOF'
#!/usr/bin/env bash
sleep 2
for f in \
  /config/Desktop/Chrome-Check.desktop \
  /config/Desktop/Claude-Desktop.desktop \
  /config/Desktop/Claude-Code.desktop \
  /config/Desktop/Update-Claude.desktop; do
  [ -f "$f" ] || continue
  cs="$(sha256sum "$f" | awk '{print $1}')"
  gio set -t string "$f" metadata::xfce-exe-checksum "$cs" 2>/dev/null || true
done
EOF
chmod +x /usr/local/bin/zeroleak-trust-desktop

mkdir -p /etc/xdg/autostart
cat > /etc/xdg/autostart/zeroleak-trust-desktop.desktop <<'EOF'
[Desktop Entry]
Type=Application
Name=ZeroLeak Trust Desktop Launchers
Exec=/usr/local/bin/zeroleak-trust-desktop
OnlyShowIn=XFCE;
X-GNOME-Autostart-enabled=true
EOF
