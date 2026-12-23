FROM alpine:3.23

ARG XRAY_VERSION=v26.11.9
ARG XRAY_SHA256=b651f7e1d9966ee2c1b1ee1bf8b52c72771824d3065dce96bbc8bcc19ed95f82

RUN apk add --no-cache iptables socat curl bind-tools python3 unzip ca-certificates \
    && curl -fsSL -o /tmp/xray.zip "https://github.com/XTLS/Xray-core/releases/download/${XRAY_VERSION}/Xray-linux-64.zip" \
    && echo "${XRAY_SHA256}  /tmp/xray.zip" | sha256sum -c - \
    && unzip -q /tmp/xray.zip xray -d /usr/local/bin/ \
    && chmod +x /usr/local/bin/xray \
    && rm -f /tmp/xray.zip

COPY vless_to_xray.py /vless_to_xray.py
COPY entrypoint.sh /entrypoint.sh
RUN sed -i 's/\r$//' /entrypoint.sh /vless_to_xray.py \
    && chmod +x /entrypoint.sh /vless_to_xray.py

ENTRYPOINT ["/entrypoint.sh"]
