# 替代方案与选型建议（Linux）

mihomo 不是唯一选择。下面按"你手上有什么、想解决什么"给出可落地的替代品，并说明各自与 mihomo 的差异。

## 一张表看清

| 工具 | 形态 | 配置方式 | 订阅兼容 | TUN/透明代理 | 适用场景 | 与 mihomo 的核心差异 |
|---|---|---|---|---|---|---|
| **mihomo**（本文档） | 内核（CLI） | YAML + `proxy-providers` | ✅ Clash 订阅原生 | ✅（需 tun 权限） | 已有 Clash 订阅、要规则分流 | 生态最全，规则/规则集/覆写机制成熟；需自己配 YAML |
| **sing-box** | 单二进制全功能内核 | JSON（1.12+ 起也支持较新格式） | ❌ 不直接吃 Clash 订阅 | ✅ 原生、跨平台统一 | 自建节点、单内核统一多协议（VLESS/VMess/Trojan/Hysteria/WireGuard/ShadowTLS…） | 功能面更宽、TUN 与 DNS 模块更现代；规则生态不如 Clash 丰富，订阅需转换 |
| **Xray-core** | 内核 | JSON | ❌ | 需配 + 第三方 | 自建 VLESS/Reality/XTLS 节点、落地机 | 主打服务端与 Reality/XTLS 传输；不做"订阅+规则分流"的终端体验 |
| **Clash Verge Rev** | 桌面 GUI（内置 mihomo） | 图形化（底层同 mihomo） | ✅ | ✅（系统服务模式） | Linux 桌面用户，不想手写 YAML | 你用的还是 mihomo 内核，只是多了界面与系统托盘；服务器/无 GUI 环境不适用 |
| **Mihomo Party** | 桌面 GUI（内置 mihomo） | 图形化 | ✅ | ✅ | 同上，另有轻量模式 | 同 Verge，产品取向不同 |
| **v2rayA** | Web 面板 + Xray/v2ray | 浏览器点选 | ✅ 支持导入多种订阅 | ✅ | 服务器上想用浏览器管理 | 面板省事但重（自带 web 服务 + 数据库）；是"管理器+内核"组合 |
| **dae** | eBPF 内核 | 类 Clash 配置（dae.conf） | 部分兼容 Clash 规则 | ✅ eBPF 级（Linux 专属） | 路由/旁路由场景追求极致转发性能 | 需较新内核（5.17+）、仅 Linux、调参偏硬核 |
| **gost** | 轻量正向代理 | 命令行/简单配置 | ❌ | 否 | 端口转发、SOCKS/HTTP 代理、级联 | 没有分流规则与订阅概念；适合纯"转发" |
| **3proxy** | 轻量代理服务 | 配置文件 | ❌ | 否 | 给内网做简单出口代理 | 同上，更老牌、更小 |
| **shadowsocks-rust** | 单协议内核 | JSON/CLI | ❌ | 否 | 只要 SS/SS2022 出口 | 只做 Shadowsocks 协议，无分组 |

## 推荐结论

- **你有 Clash 订阅、想在国内/海外服务器上用规则分流** → 继续 mihomo，本文档全套适用。
- **你是自己搭节点、追求一个内核覆盖所有协议、想要原生 TUN** → 推荐 **sing-box**（理由见下）。
- **你是 Linux 桌面用户，只想点几下** → **Clash Verge Rev**（AUR 有 `clash-verge-rev-bin`）；不想多装 Electron 就用 **Mihomo Party**。
- **你在服务器上、希望浏览器操作而不是改 YAML** → **v2rayA**。
- **你只需要把某端口转发/做成代理出口** → **gost**，装完即用，别为这个装整套规则引擎。
- **做旁路由/软路由、要类似 Clash 规则的速度** → **dae**。

## 为什么推荐 sing-box（最有力的替代）

**推荐理由**

1. **单文件、零外部资源**：官方二进制自带全部协议，不像 Clash 系常要配 `geoip.metadb`、规则集文件；
2. **TUN 与 DNS 是一等公民**：`tun` inbound + `dns` 模块对 Linux 的兼容性更好，容器/无 root 降级路径清晰，能用于 Android/iOS/桌面/服务端同一份配置思路；
3. **协议覆盖最全**：VLESS（含 Reality）、VMess、Trojan、Hysteria1/2、TUIC、WireGuard、AnyTLS、ShadowTLS、SS 等；
4. **活跃维护**：SagerNet 团队出品，社区与文档成熟。

**安装（Debian/Ubuntu 示例）**

```bash
# 官方仓库方式（需 root）
sudo curl -fsSL https://sing-box.app/gpg.key -o /etc/apt/keyrings/sagernet.asc
sudo chmod a+r /etc/apt/keyrings/sagernet.asc
echo "deb [signed-by=/etc/apt/keyrings/sagernet.asc] https://deb.sagernet.org/ * *" \
  | sudo tee /etc/apt/sources.list.d/sagernet.list >/dev/null
sudo apt update && sudo apt install -y sing-box
sing-box version
sing-box check -c /etc/sing-box/config.json
sudo systemctl enable --now sing-box
```

> 也可直接下载 GitHub Release 的 `sing-box-<ver>-linux-amd64.tar.gz` 解压到 `/usr/local/bin/sing-box`。

**适用场景**：自建节点、单机多协议、手机/桌面/服务器统一内核、需要开箱即用的 TUN 接管系统流量。

**与 mihomo 的差异**

| 维度 | mihomo | sing-box |
|---|---|---|
| 配置格式 | YAML，字段偏"产品化"（proxy-groups 一行搞定） | JSON，结构更显式（inbounds/outbounds/route/rule） |
| 订阅 | 原生 `proxy-providers` | 不直接支持，需要外部转换或脚本生成 outbounds |
| 规则能力 | rules/rule-providers 生态成熟，分流规则现成 | 规则集（rule-set）可用，但现成 Clash 规则要转换 |
| 上手成本 | 抄一份配置就能跑 | 需要理解 inbound/outbound/route 模型 |
| 组合能力 | 策略组、url-test、fallback 内置 | 需 hand-idle 用 `urltest`/`fallback` outbound 实现类似效果 |

## Clash Verge Rev / Mihomo Party（桌面 GUI）

- **关系**：二者都内置 mihomo 内核（Verge 2.5.x 内置 mihomo 1.19.3x，另带 Alpha 内核），所以本文档所有"内核侧"知识（订阅、DNS、规则坑）同样适用；
- **适用场景**：只能上 Linux 桌面、要托盘/系统代理开关/TUN 一键切；
- **差异**：GUI 会接管系统代理与 DNS，排查问题时要看 GUI 日志而非 `journalctl`；服务器/无桌面/WSL 里不要用它们，直接内核；
- **安装**：Debian 系下 `deb` 用 `sudo apt install ./Clash.Verge_xxx_amd64.deb`（`./` 不能省），Fedora 系 `sudo dnf install ./xxx.rpm`，Arch 用 AUR `clash-verge-rev-bin`。

## Xray-core / v2rayA

- **Xray-core**：自建节点（尤其 Reality/XTLS-Vision）的首选；装完是 `xray run -c config.json`，**定位是传输与协议引擎**，没有"订阅分组自动测速"这种终端体验；
- **v2rayA**：把 Xray 包装成 Web 面板，支持导入订阅、定时换节点；适合服务器上"用浏览器点配置"；代价是多了个常驻 web 服务与数据库，排错层级更多；
- **如果目标只是把订阅跑起来且锁在 mihomo，就别绕道 Xray**——跨境协议之外的功能面差别不大。

## gost / 3proxy

```bash
# gost：一行起一个带鉴权的 SOCKS5
# 下载：https://github.com/ginuerzh/gost/releases
gost -L socks5://user:pass@:1080
```

- **gost**：正向/反向代理、级联、TLS 包装、端口转发都能干，配置即命令行；
- **3proxy**：老牌小体积多协议代理（HTTP/SOCKS/透明），配置文件略古怪，但依赖极少；
- **差异**：它们都**不做规则分流、不认订阅**。如果你的需求是"给内网机器一个统一出口"，它们比 mihomo 更合适、内存更省。

## dae

- 用 eBPF 在内核态做分流，Linux 专属，性能上限最高；配置呈 Clash 风格（`dae.conf`），支持 geosite/geoip；
- **前提**：较新内核（≥5.17）、需要编译/加载 eBPF、排错门槛高；
- **适用**：OpenWrt/裸机旁路由、万兆级场景；普通 VPS 用 mihomo/sing-box 就够，不必上 dae。

## 选型决策树

```
已有 Clash 订阅？
├─ 是 ─ 服务器/无桌面 ────────── mihomo（本文档）
│        └ 桌面 GUI 用户 ─────── Clash Verge Rev / Mihomo Party
└─ 否，自己搭节点
         ├─ 要一个内核覆盖全部协议 + TUN ── sing-box
         ├─ 主打 Reality/XTLS 自建 ─────── Xray-core（+ v2rayA 当面板）
         └─ 只是要个代理出口/端口转发 ───── gost / 3proxy
```

> 无论选哪个，Linux 上的**验证方法通用**：端口监听 → 204 测试 → 出口 IP 对比（见 [verification.md](verification.md)），只是端口与 API 路径不同。
