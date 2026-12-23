# 依赖与环境前置条件

mihomo 本身是**静态编译的单二进制**，运行时几乎零依赖；真正需要准备的是系统工具与内核能力。

## 必需

| 依赖 | 用途 | 没有会怎样 |
|---|---|---|
| `curl` 或 `wget` | 下载内核、拉订阅（脚本模式） | 安装脚本直接退出 |
| `gzip` | 解压 `.gz` 发布包 | 解不开二进制 |
| `ca-certificates` | 校验 https 订阅、DoH 证书 | 拉订阅报 `x509: certificate signed by unknown authority` 或 TLS 失败 |
| `systemd`（可选但强烈建议） | 服务化运行、开机自启、日志 | 只能前台或 `nohup` 跑 |

各发行版安装命令：

```bash
# Debian / Ubuntu
sudo apt update && sudo apt install -y curl gzip ca-certificates

# Fedora / RHEL 系
sudo dnf install -y curl gzip ca-certificates

# Arch
sudo pacman -S --needed curl gzip ca-certificates
```

## 排错常用（建议装）

```bash
sudo apt install -y iproute2 dnsutils netcat-openbsd python3
```

| 工具 | 检查什么 |
|---|---|
| `ss`（`iproute2`） | 端口是否监听：`ss -lntp \| grep -E '7890\|9090'` |
| `dig`（`dnsutils`） | 域名解析：`dig +short example.com @223.5.5.5` |
| `nc`（`netcat-openbsd`） | TCP 连通性：`nc -vz 127.0.0.1 7890` |
| `python3` | `verify.sh` 解析 API 返回的 JSON |

## 仅在特定功能下需要

| 功能 | 依赖 | 说明 |
|---|---|---|
| TUN 模式（`tun.enable: true`） | `/dev/net/tun` 设备 + `CAP_NET_ADMIN` + root | 容器/精简系统里常没有 `tun` 模块（`modprobe tun`），缺了会报 `open /dev/net/tun: no such device` |
| 按进程/规则走 TUN、iptables 透明代理 | `iptables` 或 `nftables` | 需要做 NAT 重定向（`REDIRECT`/`TPROXY`）时才装 |
| 面板 UI（`http://127.0.0.1:9090/ui`） | 浏览器；或把 `ui` 目录放到配置目录 | 不装面板不影响功能，API 照样可用 |
| 订阅域名解析诊断 | `dnsutils`（`dig`） | 见 FAQ |
| 从源码编译 | Go ≥ 1.23、`git`、`make` | 普通用户无需编译，直接下二进制 |

## 网络前置检查（装之前先确认这三条）

```bash
# 1) 系统能解析订阅域名
getent hosts example.com           # 或 dig +short example.com

# 2) 能出网访问 443
curl -I -m 8 https://example.com

# 3) 系统自己的 DNS 用的是谁（配置 mihomo DNS 时的第一手参考）
cat /etc/resolv.conf
```

第 3 步很重要：**mihomo 的 `nameserver` 如果和本机可达的解析器对不上，就是最常见的 "dns resolve failed" 根因**。比如：

| 机器位置 | `/etc/resolv.conf` 参考 | mihomo 里建议的 `nameserver` |
|---|---|---|
| 国内云主机 | `100.100.x.x` 或 `223.5.5.5` | `223.5.5.5`、`119.29.29.29` |
| 海外 VPS | `8.8.8.8` / `1.1.1.1` | `1.1.1.1`、`8.8.8.8`（`1.1.1.1` 不通时换 `https://8.8.8.8/dns-query`） |
| WSL 里的 Ubuntu | `10.255.255.254`（NAT 网关） | 直接填这个网关 IP，它一定可达 |
| 容器（bridge 网络） | `127.0.0.11` | 填网桥/Docker 内置 DNS 的地址，或宿主机网关 IP |

> WSL / 容器这类环境：宿主机没开 IPv6 时，`/etc/resolv.conf` 里仍可能返回 AAAA 记录。请保持 `ipv6: false` 与 `dns.ipv6: false`，否则 mihomo 会去查 IPv6 并卡在 `Network is unreachable`。

## 能力与内核参数（只有做透明代理/TUN 才涉及）

```bash
sysctl net.ipv4.ip_forward                 # 透明代理网关需要 =1
ls -l /dev/net/tun                         # TUN 模式需要存在
nft --version || iptables --version        # 重定向规则需要其一
```

没有以上能力时，**不要开 TUN**，用 7890 端口的 HTTP/SOCKS 内核对应用做代理即可，功能完全够用。
