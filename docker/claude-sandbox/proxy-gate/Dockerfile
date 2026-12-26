FROM alpine:3.23

ARG TARGETARCH
ARG XRAY_VERSION=v26.11.9
ARG XRAY_SHA256_AMD64=b651f7e1d9966ee2c1b1ee1bf8b52c72771824d3065dce96bbc8bcc19ed95f82
ARG XRAY_SHA256_ARM64=64ed6858982a7f5eb85d88b811089063bd4f17561f4c8f44e0f1dc8e6f6430be

RUN apk add --no-cache iptables socat curl bind-tools python3 unzip ca-certificates \
    && case "${TARGETARCH:-amd64}" in \
         amd64) XRAY_ZIP="Xray-linux-64.zip"; XRAY_SHA256="${XRAY_SHA256_AMD64}" ;; \
         arm64) XRAY_ZIP="Xray-linux-arm64-v8a.zip"; XRAY_SHA256="${XRAY_SHA256_ARM64}" ;; \
         *) echo "Unsupported TARGETARCH: ${TARGETARCH}" >&2; exit 1 ;; \
       esac \
    && curl -fsSL -o /tmp/xray.zip "https://github.com/XTLS/Xray-core/releases/download/${XRAY_VERSION}/${XRAY_ZIP}" \
    && echo "${XRAY_SHA256}  /tmp/xray.zip" | sha256sum -c - \
    && unzip -q /tmp/xray.zip xray -d /usr/local/bin/ \
    && chmod +x /usr/local/bin/xray \
    && rm -f /tmp/xray.zip

COPY vless_to_xray.py /vless_to_xray.py
COPY entrypoint.sh /entrypoint.sh
RUN sed -i 's/\r$//' /entrypoint.sh /vless_to_xray.py \
    && chmod +x /entrypoint.sh /vless_to_xray.py

ENTRYPOINT ["/entrypoint.sh"]
