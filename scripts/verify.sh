#!/usr/bin/env bash
# ============================================================================
# mihomo 部署自检脚本（6 项）
#   bash scripts/verify.sh
#   bash scripts/verify.sh --config-dir /root/.config/mihomo --port 7890 --api 9090
# 环境变量：MIHOMO_SECRET（config.yaml 里 secret 非空时传入）
# 注：脚本只读不写，普通用户即可运行；读不了配置时用 sudo。
# ============================================================================
set -uo pipefail

CONFIG_DIR="${HOME}/.config/mihomo"
PORT="7890"
API="9090"
SECRET="${MIHOMO_SECRET:-}"
PASS=0
FAIL=0
WARN=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --config-dir) CONFIG_DIR="${2:-}"; shift 2 ;;
    --port)       PORT="${2:-}"; shift 2 ;;
    --api)        API="${2:-}"; shift 2 ;;
    --secret)     SECRET="${2:-}"; shift 2 ;;
    -h|--help)    sed -n '2,9p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *)            echo "未知参数：$1" >&2; exit 2 ;;
  esac
done

ok()   { PASS=$((PASS+1)); printf '\033[1;32m[PASS]\033[0m %s\n' "$*"; }
bad()  { FAIL=$((FAIL+1)); printf '\033[1;31m[FAIL]\033[0m %s\n' "$*"; }
warn() { WARN=$((WARN+1)); printf '\033[1;33m[WARN]\033[0m %s\n' "$*"; }

AUTH=()
[[ -n "$SECRET" ]] && AUTH=(-H "Authorization: Bearer ${SECRET}")

echo "== mihomo 自检：配置目录 ${CONFIG_DIR}，代理端口 ${PORT}，API ${API} =="

# 1) 版本 ---------------------------------------------------------------
if command -v mihomo >/dev/null 2>&1; then
  VER="$(mihomo -v 2>/dev/null | head -1)"
  ok "1/6 内核已安装：${VER}"
else
  bad "1/6 找不到 mihomo 可执行文件（PATH 里没有），请先运行 scripts/install.sh"
fi

# 2) 配置语法 -----------------------------------------------------------
if [[ -f "${CONFIG_DIR}/config.yaml" ]]; then
  if mihomo -d "${CONFIG_DIR}" -t >/tmp/mihomo-t.log 2>&1; then
    ok "2/6 配置语法校验通过：${CONFIG_DIR}/config.yaml"
  else
    bad "2/6 配置校验失败，详见 /tmp/mihomo-t.log："
    tail -5 /tmp/mihomo-t.log | sed 's/^/        /'
  fi
else
  bad "2/6 缺少配置文件：${CONFIG_DIR}/config.yaml"
fi

# 3) 进程 / 服务 --------------------------------------------------------
if pgrep -x mihomo >/dev/null 2>&1; then
  PID="$(pgrep -x mihomo | head -1)"
  ok "3/6 进程在运行（PID ${PID}）"
else
  bad "3/6 mihomo 进程未运行：sudo systemctl start mihomo 或 mihomo -d ${CONFIG_DIR}"
fi

# 4) 端口监听 -----------------------------------------------------------
LISTEN="$( (ss -lntp 2>/dev/null || netstat -lntp 2>/dev/null) | grep -E ":(${PORT}|${API})\b" || true )"
if echo "$LISTEN" | grep -q ":${PORT}\b"; then
  ok "4/6 代理端口 ${PORT} 已监听"
else
  bad "4/6 代理端口 ${PORT} 未监听"
fi
if echo "$LISTEN" | grep -q ":${API}\b"; then
  ok "4/6 控制 API 端口 ${API} 已监听"
else
  warn "4/6 控制 API 端口 ${API} 未监听（未配置 external-controller 可忽略）"
fi

# 5) 订阅是否加载出节点 --------------------------------------------------
API_UP=0
if curl -fsS -m 5 "${AUTH[@]}" "http://127.0.0.1:${API}/version" >/dev/null 2>&1; then
  API_UP=1
  PROV="$(curl -fsS -m 5 "${AUTH[@]}" "http://127.0.0.1:${API}/providers/proxies" 2>/dev/null || echo '{}')"
  CNT=0
  if command -v python3 >/dev/null 2>&1; then
    CNT="$(printf '%s' "$PROV" | python3 -c 'import sys,json
try:
    d=json.load(sys.stdin).get("providers",{})
    print(sum(len(v.get("proxies") or []) for v in d.values()))
except Exception:
    print(0)' 2>/dev/null)"
  fi
  if [[ "${CNT:-0}" -gt 0 ]]; then
    ok "5/6 订阅已加载：共 ${CNT} 个节点"
  else
    bad "5/6 API 可访问但没有加载到任何节点（检查订阅 URL / DNS，见 docs/faq.md）"
  fi
else
  bad "5/6 控制 API 无法访问（http://127.0.0.1:${API}），跳过节点检查"
fi

# 6) 通过代理出网 --------------------------------------------------------
CODE="$(curl -s -m 12 -x "http://127.0.0.1:${PORT}" -o /dev/null -w '%{http_code}' https://www.gstatic.com/generate_204 || echo 000)"
if [[ "$CODE" == "204" ]]; then
  ok "6/6 通过代理访问 gstatic/generate_204 返回 204（链路可用）"
else
  bad "6/6 通过代理访问失败（HTTP ${CODE}），检查节点可用性 / 规则 / 防火墙"
fi
EXTRA="$(curl -s -m 12 -x "http://127.0.0.1:${PORT}" -o /dev/null -w '%{http_code}' https://www.google.com || echo 000)"
echo "     参考：经代理访问 google.com -> HTTP ${EXTRA}；直连 -> HTTP $(curl -s -m 6 -o /dev/null -w '%{http_code}' https://www.google.com || echo 000)"

echo "== 结果：通过 ${PASS} 项，失败 ${FAIL} 项，警告 ${WARN} 项 =="
[[ "$FAIL" -eq 0 ]]
