#!/usr/bin/env bash
# ============================================================================
# mihomo 安装脚本（Linux）
#   - 自动识别 CPU 架构，从 GitHub Release 下载官方二进制
#   - 安装到 /usr/local/bin/mihomo
#   - 生成配置目录，缺省时放入示例配置（记得改订阅 URL）
#   - 写入 systemd 单元，但【默认不 enable、不启动】，需显式 --enable-service
#
# 用法：
#   sudo bash scripts/install.sh
#   sudo bash scripts/install.sh --enable-service
#   sudo bash scripts/install.sh --version 1.19.35 --variant v3 --config-dir /etc/mihomo
# ============================================================================
set -euo pipefail

REPO="MetaCubeX/mihomo"
VERSION="${VERSION:-}"                 # 留空则取 GitHub 最新 release
VARIANT="v1"                           # amd64 指令集等级：v1(通用) / v2 / v3(需 AVX2)
CONFIG_DIR="${HOME}/.config/mihomo"
ENABLE_SERVICE=0
START_NOW=0
NO_UNIT=0
BIN_PATH="/usr/local/bin/mihomo"
UNIT_PATH="/etc/systemd/system/mihomo.service"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"

log()  { printf '\033[1;32m[+]\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[!]\033[0m %s\n' "$*"; }
die()  { printf '\033[1;31m[x]\033[0m %s\n' "$*" >&2; exit 1; }

usage() {
  sed -n '2,16p' "$0" | sed 's/^# \{0,1\}//'
  exit 0
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --version)     VERSION="${2:-}"; shift 2 ;;
    --variant)     VARIANT="${2:-v1}"; shift 2 ;;
    --config-dir)  CONFIG_DIR="${2:-}"; shift 2 ;;
    --enable-service) ENABLE_SERVICE=1; START_NOW=1; shift ;;
    --no-unit)     NO_UNIT=1; shift ;;
    -h|--help)     usage ;;
    *)             die "未知参数：$1（用 --help 查看用法）" ;;
  esac
done

[[ $EUID -eq 0 ]] || die "请用 root 运行：sudo bash $0 $*"

# ---------- 1. 依赖检查 ------------------------------------------------------
for cmd in curl gzip install; do
  command -v "$cmd" >/dev/null 2>&1 || die "缺少依赖：$cmd（见 docs/dependencies.md）"
done

# ---------- 2. 确定架构与下载文件名 -----------------------------------------
MACHINE="$(uname -m)"
case "$MACHINE" in
  x86_64|amd64)   BUILD="amd64-${VARIANT}" ;;
  aarch64|arm64)  BUILD="arm64" ;;
  armv7l|armv7)   BUILD="armv7" ;;
  riscv64)        BUILD="riscv64" ;;
  i386|i686)      BUILD="386" ;;
  loongarch64)    BUILD="loong64-abi2" ;;
  s390x)          BUILD="s390x" ;;
  *)              die "暂不支持的架构：$MACHINE（可手动到 https://github.com/${REPO}/releases 下载）" ;;
esac

if [[ -z "$VERSION" ]]; then
  log "查询最新版本 ..."
  VERSION="$(curl -fsSL --max-time 15 "https://api.github.com/repos/${REPO}/releases/latest" \
    | sed -n 's/.*"tag_name": *"v\([^"]*\)".*/\1/p' | head -1 || true)"
fi
[[ -n "$VERSION" ]] || VERSION="1.19.35"   # API 不可用时的兜底版本
log "目标版本：v${VERSION}，构建：linux-${BUILD}"

URL="https://github.com/${REPO}/releases/download/v${VERSION}/mihomo-linux-${BUILD}-v${VERSION}.gz"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

# ---------- 3. 下载并安装二进制 ---------------------------------------------
log "下载：${URL}"
curl -fL --retry 3 --connect-timeout 15 -o "${TMP_DIR}/mihomo.gz" "$URL" \
  || die "下载失败。可能是版本号/构建名不匹配，请到 Release 页确认文件名。"

gzip -dc "${TMP_DIR}/mihomo.gz" > "${TMP_DIR}/mihomo"
chmod 0755 "${TMP_DIR}/mihomo"
install -m 0755 "${TMP_DIR}/mihomo" "$BIN_PATH"
log "已安装：${BIN_PATH}（$( "$BIN_PATH" -v | head -1 )）"

# ---------- 4. 准备配置目录 --------------------------------------------------
mkdir -p "${CONFIG_DIR}/providers"
if [[ ! -f "${CONFIG_DIR}/config.yaml" ]]; then
  cp "${PROJECT_DIR}/config/config.example.yaml" "${CONFIG_DIR}/config.yaml"
  chmod 600 "${CONFIG_DIR}/config.yaml"
  warn "已放入示例配置：${CONFIG_DIR}/config.yaml"
  warn "请先修改其中的 proxy-providers.sub1.url 为你的订阅地址，再启动！"
else
  log "已存在配置文件，保持不变：${CONFIG_DIR}/config.yaml"
fi

# ---------- 5. 安装 systemd 单元（不 enable） --------------------------------
if [[ "$NO_UNIT" -eq 0 ]] && command -v systemctl >/dev/null 2>&1; then
  sed "s#-d /etc/mihomo#-d ${CONFIG_DIR}#" "${PROJECT_DIR}/systemd/mihomo.service" > "$UNIT_PATH"
  chmod 644 "$UNIT_PATH"
  systemctl daemon-reload
  log "已写入 systemd 单元：${UNIT_PATH}（未启用自启）"

  if [[ "$ENABLE_SERVICE" -eq 1 ]]; then
    systemctl enable mihomo >/dev/null 2>&1 || true
    systemctl restart mihomo
    log "已启用自启并启动：systemctl status mihomo"
  else
    log "需要时手动启动：sudo systemctl enable --now mihomo"
    log "或临时前台运行：mihomo -d ${CONFIG_DIR}"
  fi
else
  log "跳过 systemd 单元（--no-unit 或系统无 systemctl）"
fi

cat <<EOF

下一步：
  1. 编辑 ${CONFIG_DIR}/config.yaml，填好订阅 URL
  2. 校验：mihomo -d ${CONFIG_DIR} -t
  3. 启动：sudo systemctl start mihomo     # 或 mihomo -d ${CONFIG_DIR}
  4. 自检：sudo bash ${SCRIPT_DIR}/verify.sh --config-dir ${CONFIG_DIR}
EOF
