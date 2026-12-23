#!/usr/bin/env bash
# ============================================================================
# 离线（type: file）模式下的订阅刷新脚本
#   用法：SUB_URL='https://.../subscribe?token=xxx&flag=clash' bash scripts/update-subscription.sh
#         bash scripts/update-subscription.sh --config-dir ~/.config/mihomo
#   会自动从 config.yaml 的 proxy-providers 段里找 url（若未显式给 SUB_URL）
# ============================================================================
set -euo pipefail

CONFIG_DIR="${HOME}/.config/mihomo"
while [[ $# -gt 0 ]]; do
  case "$1" in
    --config-dir) CONFIG_DIR="${2:-}"; shift 2 ;;
    -h|--help)    sed -n '2,8p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *)            echo "未知参数：$1" >&2; exit 2 ;;
  esac
done

OUT="${CONFIG_DIR}/providers/sub1.yaml"
if [[ -z "${SUB_URL:-}" ]]; then
  SUB_URL="$(grep -E '^\s*url:\s*"?https?://' "${CONFIG_DIR}/config.yaml" | head -1 | sed -E 's/^\s*url:\s*"?([^"]+)"?.*/\1/')"
fi
[[ -n "$SUB_URL" ]] || { echo "[x] 找不到订阅 URL，请用 SUB_URL=... 传入" >&2; exit 1; }

mkdir -p "$(dirname "$OUT")"
TMP="${OUT}.tmp"
curl -fsSL --retry 2 --connect-timeout 15 --max-time 60 \
  -A "clash-verge/v2.5.10" \
  -o "$TMP" "$SUB_URL" || { echo "[x] 下载失败" >&2; rm -f "$TMP"; exit 1; }

if ! grep -qE '^\s*proxies\s*:' "$TMP"; then
  echo "[x] 返回内容不是 Clash 格式（缺少 proxies:），可能拿到的是 base64 订阅，需先做订阅转换" >&2
  head -c 120 "$TMP" >&2; echo >&2
  rm -f "$TMP"; exit 1
fi

mv "$TMP" "$OUT"
chmod 600 "$OUT"
echo "[+] 已更新 ${OUT}（$(grep -cE '^\s*-\s*\{?\s*name:' "$OUT" || true) 个节点条目）"
echo "[i] 让 mihomo 重新加载：sudo systemctl restart mihomo"
