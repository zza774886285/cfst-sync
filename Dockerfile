FROM python:3.12-alpine

ARG TARGETARCH=amd64
ARG CFST_VERSION=v2.3.5

# CFST 的 release tar 从某个版本起带了一层顶层目录（cfst_linux_<arch>/），
# 直接解到 /opt 会让 /opt/cfst、/opt/ip.txt 不存在导致构建失败，这里用 find 兜住两种打包结构。
RUN set -eux; \
    apk add --no-cache ca-certificates curl tar tzdata; \
    case "${TARGETARCH}" in \
      amd64|arm64) arch="${TARGETARCH}" ;; \
      *) echo "Unsupported TARGETARCH: ${TARGETARCH}" >&2; exit 1 ;; \
    esac; \
    mkdir -p /opt /data /tmp/cfst-extract; \
    curl -fsSL "https://github.com/XIU2/CloudflareSpeedTest/releases/download/${CFST_VERSION}/cfst_linux_${arch}.tar.gz" \
      -o /tmp/cfst.tar.gz; \
    tar -xzf /tmp/cfst.tar.gz -C /tmp/cfst-extract; \
    cfst_bin="$(find /tmp/cfst-extract -maxdepth 2 -type f -name cfst | head -n 1)"; \
    ip4="$(find /tmp/cfst-extract -maxdepth 2 -type f -name ip.txt | head -n 1)"; \
    ip6="$(find /tmp/cfst-extract -maxdepth 2 -type f -name ipv6.txt | head -n 1)"; \
    test -n "${cfst_bin}"; test -n "${ip4}"; test -n "${ip6}"; \
    cp -f "${cfst_bin}" /opt/CloudflareST; \
    cp -f "${ip4}" /opt/ip.txt; \
    cp -f "${ip6}" /opt/ipv6.txt; \
    rm -rf /tmp/cfst-extract /tmp/cfst.tar.gz; \
    chmod +x /opt/CloudflareST; \
    test -x /opt/CloudflareST; \
    test -s /opt/ip.txt; \
    test -s /opt/ipv6.txt

WORKDIR /opt/cfst-sync
COPY app /opt/cfst-sync/app

ENV DATA_DIR=/data \
    UI_HOST=0.0.0.0 \
    UI_PORT=8765 \
    PYTHONUNBUFFERED=1

EXPOSE 8765

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD python3 -c "import urllib.request, os; h=os.getenv('UI_HOST','0.0.0.0'); h='127.0.0.1' if h in ('0.0.0.0','::','') else h; urllib.request.urlopen(f'http://{h}:{os.getenv(\"UI_PORT\",\"8765\")}/api/health', timeout=3)" || exit 1

ENTRYPOINT ["python3", "-m", "app.main"]
