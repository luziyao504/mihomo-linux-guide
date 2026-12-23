#!/usr/bin/env bash
# ============================================================================
# mihomo 卸载脚本
#   sudo bash scripts/uninstall.sh              # 停服务、删单元与二进制，保留配置
#   sudo bash scripts/uninstall.sh --purge      # 同时删除配置目录（含订阅缓存）
# ============================================================================
set -euo pipefail

PURGE=0
CONFIG_DIR="${HOME}/.config/mihomo"
BIN_PATH="/usr/local/bin/mihomo"
UNIT_PATH="/etc/systemd/system/mihomo.service"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --purge)      PURGE=1; shift ;;
    --config-dir) CONFIG_DIR="${2:-}"; shift 2 ;;
    *)            echo "未知参数：$1" >&2; exit 1 ;;
  esac
done

[[ $EUID -eq 0 ]] || { echo "请用 root 运行：sudo bash $0" >&2; exit 1; }

if command -v systemctl >/dev/null 2>&1; then
  systemctl stop mihomo 2>/dev/null || true
  systemctl disable mihomo 2>/dev/null || true
fi
rm -f "$UNIT_PATH"
command -v systemctl >/dev/null 2>&1 && systemctl daemon-reload || true
rm -f "$BIN_PATH"
echo "[+] 已移除二进制与服务单元"

if [[ "$PURGE" -eq 1 ]]; then
  rm -rf "$CONFIG_DIR"
  echo "[+] 已删除配置目录：$CONFIG_DIR"
else
  echo "[i] 配置目录保留在：$CONFIG_DIR（加 --purge 可一并删除）"
fi
