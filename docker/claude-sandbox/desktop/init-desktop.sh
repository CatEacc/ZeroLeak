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
EOF
chmod 644 /etc/profile.d/zeroleak-proxy.sh

# Wrapper: Chrome with forced proxy-gate + WebRTC/QUIC lock
cat > /usr/local/bin/zeroleak-chrome <<'EOF'
#!/usr/bin/env bash
export HTTP_PROXY="http://127.0.0.1:10809"
export HTTPS_PROXY="http://127.0.0.1:10809"
export NO_PROXY="localhost,127.0.0.1"
BIN="$(command -v google-chrome-stable || command -v chromium-browser || command -v chromium)"
TARGET="${1:-https://cateacc.github.io/check.html}"
exec "$BIN" \
  --proxy-server="http://127.0.0.1:10809" \
  --force-webrtc-ip-handling-policy=disable_non_proxied_udp \
  --disable-quic \
  --no-first-run \
  --no-default-browser-check \
  --no-sandbox \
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
exec xfce4-terminal --title="Update Claude Desktop & Claude Code" -e 'bash -lc "source /etc/profile.d/zeroleak-proxy.sh; echo \"[ZeroLeak] Updating Claude Desktop (official APT) and Claude Code CLI...\"; sudo -E apt-get update && sudo -E apt-get install --only-upgrade -y claude-desktop && sudo -E npm install -g @anthropic-ai/claude-code@latest; echo; read -rp \"Done. Press Enter to close...\" _"'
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

chmod 755 /config/Desktop/*.desktop
chown abc:abc /config/Desktop /config/workspace
# Owned by root:root (0755, non-writable by abc) so XFCE 4.18+ treats launchers
# as system-trusted without calling gvfs-metadata (which times out in webtop).
chown root:root /config/Desktop/*.desktop
