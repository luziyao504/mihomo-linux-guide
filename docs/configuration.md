# 配置（URL 订阅导入）

配置文件固定叫 `config.yaml`，放在 `-d` 指定的目录里（`~/.config/mihomo/` 或 `/etc/mihomo/`）。
完整示例见 [`config/config.example.yaml`](../config/config.example.yaml)，最小版见 [`config/config.minimal.yaml`](../config/config.minimal.yaml)。

## URL 导入的三条路

| 方式 | 配置写法 | 优点 | 缺点 | 适合 |
|---|---|---|---|---|
| **A. 内核拉取（推荐）** | `proxy-providers.<name>.type: http` + `url` | 自动定时更新、节点与规则解耦 | 依赖 mihomo 自己的 DNS 能解析订阅域名 | 长期运行 |
| **B. 本地文件** | `proxy-providers.<name>.type: file` + `path` | 完全绕开内核 DNS，更新时机自己控 | 需要自己 `curl` 刷新（可用 cron） | DNS 异常 / 受限网络 |
| **C. 整份配置覆盖** | 直接 `curl -o config.yaml "$URL"` | 一条命令、服务商规则最全 | 每次更新覆盖你的自定义规则 | 临时用 / 订阅本身很完善 |

无论哪种，**订阅必须是 Clash 格式**（顶层含 `proxies:`）：

```bash
curl -sL "订阅URL" | head -5
# 出现 proxies:  -> Clash 格式，可用
# 出现一长串 base64（如 dmxlc3M6Ly8...）-> v2ray 格式，需要先做订阅转换
```

---

## A. `proxy-providers`（type: http）

```yaml
proxy-providers:
  sub1:
    type: http
    url: "https://example.com/api/v1/client/subscribe?token=YOUR_TOKEN&flag=clash"
    path: ./providers/sub1.yaml
    interval: 3600
    proxy: DIRECT
    exclude-filter: "剩余|流量|到期|重置|套餐|官网|防失联|客服|订阅|网址|续费|过期"
    health-check:
      enable: true
      url: https://www.gstatic.com/generate_204
      interval: 300
    override:
      udp: true
```

| 字段 | 必填 | 说明 |
|---|---|---|
| `type` | ✅ | `http`：由 mihomo 拉取并定时更新；`file`：只读本地 |
| `url` | ✅（http） | 订阅地址。能带 `&flag=clash` / `&flag=meta` 的优先带上，返回 Clash 格式 |
| `path` | ✅ | 缓存文件位置，相对 `-d` 目录；首次拉取成功后会落盘 |
| `interval` | | 自动更新秒数；`0` 或省略则只在启动时拉一次 |
| `proxy` | | 拉订阅时用的出站。`DIRECT` = 直连；填代理组名则经代理拉取 |
| `filter` / `exclude-filter` | | 正则白名单 / 黑名单，按**节点名**筛选。很多订阅头部有“剩余流量/到期时间”等信息节点，用 `exclude-filter` 清掉，否则会被选中导致全部流量走无效节点 |
| `health-check` | | 定期测节点延迟。`url` 用 `generate_204` 这类极小响应；`interval` 建议 300 |
| `override` | | 对导入节点统一追加字段，如 `udp: true`、`skip-cert-verify: false` |

**更新行为**：启动时拉一次（失败则沿用磁盘上旧缓存）；之后每 `interval` 秒拉一次；也可手动触发（见下）。

```bash
# 手动刷新某个 provider（secret 为 config.yaml 里的值，为空可去掉 -H）
curl -X PUT http://127.0.0.1:9090/providers/proxies/sub1 \
  -H "Authorization: Bearer 你的secret"

# 查看 provider 里加载了多少节点
curl -s http://127.0.0.1:9090/providers/proxies/sub1 | python3 -m json.tool | head -20
```

## B. `proxy-providers`（type: file）

```yaml
proxy-providers:
  sub1:
    type: file
    path: ./providers/sub1.yaml
    health-check:
      enable: true
      url: https://www.gstatic.com/generate_204
      interval: 300
```

配套刷新：

```bash
bash scripts/update-subscription.sh --config-dir ~/.config/mihomo
# 脚本会从 config.yaml 里找 url，也可以显式传：SUB_URL='https://...' bash scripts/update-subscription.sh
```

建议放 crontab：`0 */6 * * * /path/to/update-subscription.sh && systemctl restart mihomo`。
注意：file 模式下 `config.yaml` 里仍需保留 `url` 字段供脚本读取（mihomo 不会用它去联网）。

## C. 整份配置直接覆盖

```bash
curl -sL -o ~/.config/mihomo/config.yaml "订阅URL"
mihomo -d ~/.config/mihomo -t && systemctl restart mihomo
```

适合先跑通、或服务商已经给好完整规则的情形；日常要改端口/DNS 建议改回 A。

---

## `proxy-groups`：别让默认选中"信息节点"

```yaml
proxy-groups:
  - name: AUTO                 # 先定义自动测速组
    type: url-test
    use: [sub1]
    url: https://www.gstatic.com/generate_204
    interval: 300
    tolerance: 50
  - name: PROXY                # 再定手动组，第一项放 AUTO 作为默认
    type: select
    proxies: [AUTO]
    use: [sub1]
```

- `type: select`：手动选，默认选中列表**第一项**。
- `type: url-test`：自动选延迟最低；`tolerance` 是切换容忍差值，避免抖动。
- `type: fallback`：按顺序用第一个可用的。
- 组的 `proxies` 与 `use` 可以共存：`proxies` 放组名/内置出站（`DIRECT`/`REJECT`），`use` 引入整个 provider。
- **常见坑**：只写 `use: [sub1]` 时，默认选中订阅返回的第一个节点；若订阅第一条是“剩余流量：xxx GB”，实际流量就会全撞到无效节点上。两种解法：`exclude-filter` 过滤 + 把 `AUTO` 放在组的首位。

## `dns`：失败率最高的部分

```yaml
dns:
  enable: true
  ipv6: false
  enhanced-mode: fake-ip
  fake-ip-range: 198.18.0.1/16
  default-nameserver: [223.5.5.5, 119.29.29.29]     # 引导：纯 IP，解析下面的 DoH 域名
  nameserver: ["https://223.5.5.5/dns-query", "https://120.53.53.53/dns-query"]
  proxy-server-nameserver: [223.5.5.5, 119.29.29.29] # 解析订阅/节点服务器域名，直连
  fallback: ["https://1.1.1.1/dns-query", "https://8.8.8.8/dns-query"]
```

| 配置 | 作用 | 注意 |
|---|---|---|
| `default-nameserver` | 解析 DoH/DoT 服务器自身域名 | **只能填纯 IP** |
| `nameserver` | 应用查询 | 别用域名；机器在海外就别写国内 DNS |
| `proxy-server-nameserver` | 解析 provider 的订阅域名与节点 `server` 域名 | 走直连，不走代理；**建议必配** |
| `enhanced-mode` | `fake-ip` 响应快；`redir-host` 用于需要真实 IP 的场景 | TUN/透明代理一般用 `fake-ip` |
| `ipv6: false` | 不返回 AAAA | 机器无 IPv6 时必须 false |

对外国机房/无国内 DNS 可达的场景，整段换成：

```yaml
dns:
  enable: true
  ipv6: false
  enhanced-mode: fake-ip
  default-nameserver: [1.1.1.1, 8.8.8.8]
  nameserver: [1.1.1.1, 8.8.8.8]
  proxy-server-nameserver: [1.1.1.1, 8.8.8.8]
```

> 经验值：**先 `cat /etc/resolv.conf`，把网关 DNS 或系统实际可用的 DNS 填进 `nameserver` 与 `proxy-server-nameserver`**，再把 DoH 留作备选。这一步能避开绝大部分 `dns resolve failed`。

## `rules` 与内置出站

```yaml
rules:
  - IP-CIDR,127.0.0.0/8,DIRECT,no-resolve
  - IP-CIDR,10.0.0.0/8,DIRECT,no-resolve
  - IP-CIDR,192.168.0.0/16,DIRECT,no-resolve
  - MATCH,PROXY
```

- 内置出站：`DIRECT`（直连）、`REJECT`（拒绝）、`REJECT-DROP`、`PASS`。
- 内网地址段加 `no-resolve` 避免额外 DNS 查询。
- `MATCH` 必须放最后；想省事就 `MATCH,PROXY`，想精细再引入 `rule-providers`（geosite/geoip 规则集）。

## `external-controller` 与 `secret`

```yaml
external-controller: 127.0.0.1:9090
secret: "your-strong-password"
```

- 仅本机管理 → 保持 `127.0.0.1`，`secret` 可空。
- 要从外部访问面板/API → 必须设 `secret`，并配防火墙/IP 白名单；mihomo **没有内置账号体系**，`secret` 就是唯一凭证。

## 改完配置后的标准动作

```bash
mihomo -d ~/.config/mihomo -t        # 1. 语法+语义校验，必须 success
systemctl restart mihomo             # 2. 重启使配置生效（前台模式则 Ctrl-C 再起）
bash scripts/verify.sh               # 3. 六项自检
```

热重载：`kill -HUP $(pgrep -x mihomo)`（只对部分配置生效，稳妥仍用 restart）。
