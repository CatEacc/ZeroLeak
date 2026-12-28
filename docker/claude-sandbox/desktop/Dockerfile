FROM lscr.io/linuxserver/webtop:ubuntu-xfce

ENV DEBIAN_FRONTEND=noninteractive

# Base utilities + CJK fonts (renders Chinese cleanly while OS locale stays en_US.UTF-8)
RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates \
    curl \
    gnupg \
    gvfs \
    fonts-liberation \
    fonts-dejavu-core \
    fonts-ubuntu \
    fonts-freefont-ttf \
    fonts-noto-cjk \
    xfce4-terminal \
    && rm -rf /var/lib/apt/lists/*

# Official Google Chrome (amd64) or Chromium (arm64)
RUN arch="$(dpkg --print-architecture)" \
    && if [ "$arch" = "amd64" ]; then \
         curl -fsSL https://dl.google.com/linux/linux_signing_key.pub \
           | gpg --dearmor -o /usr/share/keyrings/google-chrome.gpg \
         && echo "deb [arch=amd64 signed-by=/usr/share/keyrings/google-chrome.gpg] https://dl.google.com/linux/chrome/deb/ stable main" \
           > /etc/apt/sources.list.d/google-chrome.list \
         && apt-get update && apt-get install -y --no-install-recommends google-chrome-stable; \
       else \
         apt-get update && (apt-get install -y --no-install-recommends chromium-browser || apt-get install -y --no-install-recommends chromium); \
       fi \
    && rm -rf /var/lib/apt/lists/*

# Official Anthropic Claude Desktop for Linux (Beta, official APT repo)
RUN curl -fsSLo /usr/share/keyrings/claude-desktop-archive-keyring.asc \
      https://downloads.claude.ai/claude-desktop/key.asc \
    && echo "deb [signed-by=/usr/share/keyrings/claude-desktop-archive-keyring.asc] https://downloads.claude.ai/claude-desktop/apt/stable stable main" \
      > /etc/apt/sources.list.d/claude-desktop.list \
    && apt-get update && apt-get install -y --no-install-recommends claude-desktop \
    && rm -rf /var/lib/apt/lists/*

# Official Node.js 22 LTS + Claude Code CLI
RUN curl -fsSL -o /tmp/nodesource_setup_22.sh https://deb.nodesource.com/setup_22.x \
    && bash /tmp/nodesource_setup_22.sh \
    && rm -f /tmp/nodesource_setup_22.sh \
    && apt-get install -y --no-install-recommends nodejs \
    && node -v | grep -qE '^v22\.' \
    && npm install -g @anthropic-ai/claude-code \
    && npm cache clean --force \
    && rm -rf /var/lib/apt/lists/*

COPY init-desktop.sh /custom-cont-init.d/99-zeroleak-desktop
RUN sed -i 's/\r$//' /custom-cont-init.d/99-zeroleak-desktop \
    && chmod +x /custom-cont-init.d/99-zeroleak-desktop
