# 常见问题（FAQ）

按报错现象查。每条都给出**原因 → 验证命令 → 修复**。

---

## 1. `initial proxy provider sub1 error: Get "https://...": EOF` 或 `dns resolve failed: context deadline exceeded`

**原因**：mihomo 自己去解析订阅域名失败。多数不是墙的问题，而是它配置的 DNS 在这台机器上不可达（典型：海外 VPS 写了 `223.5.5.5`；国内机器只写 `1.1.1.1`；WSL/容器里写的 DNS 与系统实际解析器不一致）。

**验证**：

```bash
cat /etc/resolv.conf                 # 系统实际在用哪个 DNS
getent hosts 订阅域名                 # 系统能不能解析
dig +short 订阅域名 @223.5.5.5        # 该 DNS 能不能解析
curl -v -m 8 -o /dev/null "https://订阅域名/..."   # 主机直连能不能通
```

**修复**（三选一，优先级从高到低）：

1. 把 `dns.nameserver` 与 `dns.proxy-server-nameserver` 换成**本机已证明可达**的解析器（见 [dependencies.md](dependencies.md) 的对照表）；
2. 加 `hosts:` 把订阅域名钉到 IP（先 `dig +short 域名` 拿 IP；Cloudflare 的 IP 会变，只作临时手段）；
3. 换 `type: file` 方案：`curl -o providers/sub1.yaml "$URL"` 后用 [`config/config.file-provider.yaml`](../config/config.file-provider.yaml)。

> 区分点：若主机 `curl` 也解析不了 → 机器本身出网/DNS 有问题；若 `curl` 200 而 mihomo 报错 → 纯配置问题。

## 2. 订阅返回 `403` / `401`

- `token` 失效、过期或被重置：去服务商面板复制最新订阅链接；
- 测试时把 token 替换成了占位符（`token=xxx`）也会 403；
- 服务商限定 UA：`proxy-providers` 用 mihomo 自己的 UA，一般没问题；用 `curl` 测试时加 `-A "clash-verge/v2.5.10"` 再试。

## 3. 订阅返回 200，但节点数是 0 / mihomo 说解析失败

**原因**：返回的不是 Clash 格式（多半是 base64 的 v2ray 订阅）。

```bash
curl -sL "$URL" | head -c 200; echo
```

- 出现 `proxies:` → Clash 格式，正常；
- 出现 `dmxlc3M6Ly8...` 之类长串 → base64，需要先过订阅转换（服务商后台通常有「Clash 订阅」入口，或自建 subconverter / Sub-Store），拿到 Clash 链接再填进配置。

## 4. 代理端口通了，但访问 google 超时 / 全走无效节点

**原因**：`proxy-groups` 默认选中序列里第一个节点，而订阅第一项常是“剩余流量：xx GB”“套餐到期”这类**信息占位节点**。

**验证**：

```bash
curl -s http://127.0.0.1:9090/proxies/PROXY | python3 -c 'import sys,json;print(json.load(sys.stdin)["now"])'
```

**修复**：给 provider 加 `exclude-filter`（见示例配置）**并**让 `PROXY` 组的 `proxies` 第一项为 `AUTO`；或手动在面板切到真实节点。

## 5. `illegal instruction (core dumped)`

**原因**：下载了 `amd64-v3` 但 CPU 不支持 AVX2。

```bash
grep -o -m1 avx2 /proc/cpuinfo || echo "no avx2"
```

**修复**：`sudo bash scripts/install.sh --variant v1`。

## 6. `address already in use`（7890 或 9090 被占）

```bash
ss -lntp | grep -E ':7890|:9090'
systemctl stop clash-verge-mihomo 2>/dev/null   # 桌面客户端可能已占端口
```

**修复**：停掉占用进程，或改 `mixed-port` / `external-controller` 端口。

## 7. `open /dev/net/tun: no such device` / `operation not permitted`

**原因**：开了 `tun.enable: true` 但环境没有 tun 设备或无权限。WSL、容器、部分精简系统常见。

**修复**：

```bash
sudo modprobe tun && ls -l /dev/net/tun     # 宿主机加载 tun 模块
```

仍不行就**关掉 TUN**（`tun.enable: false`，删除该段），改用 7890 端口的 HTTP/SOCKS 显式代理；容器需 `--cap-add=NET_ADMIN --device=/dev/net/tun`。

## 8. IPv6 相关：`Network is unreachable`

**原因**：域名有 AAAA 记录但本机无 IPv6，mihomo 去查/连 IPv6 卡住。

**修复**：保持 `ipv6: false` 与 `dns.ipv6: false`；`/etc/resolv.conf` 里若只有 IPv6 DNS 也会出问题，改成 IPv4。

## 9. WSL 特有

- `resolv.conf` 里的 `10.255.255.254` 是 NAT 网关 DNS，**可以用**且最稳；写进 mihomo 的 `nameserver` 即可。
- WSL 重启后 systemd 服务不会自动跑（本仓库默认就不自启）：`wsl -d <distro> -u root systemctl start mihomo`。
- 已在 WSL 里跑 mihomo，Windows 侧要用 7890：`allow-lan: true`，Windows 连 `WSL_IP:7890`（`ip -4 addr show eth0` 查；WSL2 NAT 模式下 IP 每次重启可能变化）。

## 10. 改完配置不生效

- 改了 `config.yaml` 必须 `systemctl restart mihomo`（`systemctl reload` 不等于重载配置，本服务未定义 reload）；
- 确认你改的是服务实际用的目录：`systemctl cat mihomo | grep ExecStart`，常见错误是 `-d` 指到 `/etc/mihomo` 而你改了 `~/.config/mihomo`；
- 校验通过不等于运行 OK：`mihomo -t` 不拉订阅，重启后仍要看 `journalctl -u mihomo -n 30`。

## 11. 安全提醒

- `external-controller` 暴露公网且 `secret` 为空 = 任何人可改你配置、看全部流量；务必 `127.0.0.1` + 非空 secret，或只用 SSH 隧道。
- 订阅链接 = 账号凭证，贴日志前先脱敏；一旦泄露去面板重置 token。
- root 密码建议强密码或改密钥登录；本仓库所有脚本均不再需要密码即可复现（凭据不入库）。
