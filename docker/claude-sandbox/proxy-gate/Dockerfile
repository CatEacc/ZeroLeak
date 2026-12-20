FROM alpine:3.20

RUN apk add --no-cache iptables socat curl bind-tools python3 unzip ca-certificates \
    && curl -fsSL -o /tmp/xray.zip https://github.com/XTLS/Xray-core/releases/latest/download/Xray-linux-64.zip \
    && unzip -q /tmp/xray.zip xray -d /usr/local/bin/ \
    && chmod +x /usr/local/bin/xray \
    && rm -f /tmp/xray.zip

COPY vless_to_xray.py /vless_to_xray.py
COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh /vless_to_xray.py

ENTRYPOINT ["/entrypoint.sh"]
