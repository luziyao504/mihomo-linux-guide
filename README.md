# mihomo · Linux 部署指南（URL 订阅版）

**简体中文** | [English](README.en.md)

一套可直接复制、可复现的 **mihomo（原 Clash Meta 内核）在 Linux 上的安装、配置、启动、验证** 文档与脚本集合。
重点覆盖「用订阅 URL 导入节点」（`proxy-providers`）这一最常见的用法，并给出 Linux 下更合适的替代工具选型对比。

> 适用于 mihomo **v1.19.x**（本文档以 v1.19.35 验证），Ubuntu / Debian / Fedora / Arch 等主流发行版通用。

## 目录结构

```
mihomo-linux-guide/
├── README.md                      # 项目说明（本文件，中文）
├── README.en.md                   # English overview
├── LICENSE                        # MIT 许可
├── .gitignore
├── Makefile                       # make install / verify / uninstall
├── config/
│   ├── config.example.yaml        # 完整示例：URL 订阅 + 双策略组 + DNS
│   ├── config.minimal.yaml        # 最小可用：仅 URL 订阅
│   └── config.file-provider.yaml  # 离线方案：本地文件导入（curl + type: file）
├── systemd/
│   └── mihomo.service             # systemd 单元模板（不含自启，需手动 enable）
├── scripts/
│   ├── install.sh                 # 一键安装：自动识别架构、下载、装二进制、可选装 systemd
│   ├── uninstall.sh               # 卸载
│   ├── verify.sh                  # 六项自检：版本 / 服务 / 端口 / 订阅 / 代理 / 出口
│   └── update-subscription.sh     # 离线模式下定时刷新订阅
├── docs/
│   ├── install.md                 # 四种安装方式（二进制 / deb / rpm / docker）
│   ├── dependencies.md            # 依赖与系统前置条件
│   ├── configuration.md           # URL 订阅配置详解（字段逐个讲）
│   ├── startup.md                 # 启动方式与进程管理
│   ├── verification.md            # 验证清单与排错命令
│   ├── faq.md                     # 常见报错与修复（含 DNS 超时、IPv6 不可达）
│   └── alternatives.md            # Linux 替代方案对比与选型建议
└── .github/workflows/ci.yml       # CI：YAML 语法校验 + Shell 语法检查
```

## 快速开始

```bash
git clone https://github.com/<your-name>/mihomo-linux-guide.git
cd mihomo-linux-guide

# 1) 安装内核（默认不自启；加 --enable-service 才会注册开机自启）
sudo bash scripts/install.sh

# 2) 放配置：把 config.example.yaml 复制为正式配置并填入你的订阅 URL
sudo cp config/config.example.yaml ~/.config/mihomo/config.yaml
sudo nano ~/.config/mihomo/config.yaml        # 替换 url: 那一行

# 3) 校验 → 启动 → 验证
mihomo -d ~/.config/mihomo -t
sudo bash scripts/install.sh --enable-service # 或手动运行：mihomo -d ~/.config/mihomo
sudo bash scripts/verify.sh
```

## 三条核心原则

1. **订阅必须能被 mihomo 自己解析**：`proxy-providers` 只认 Clash 格式（含 `proxies:` 的 YAML）。base64 / v2ray 链接要先转成 Clash 订阅。
2. **DNS 是这类部署 90% 的失败原因**：`nameserver` 用纯 IP 或 DoH，并显式配 `default-nameserver`（引导）与 `proxy-server-nameserver`（解析节点域名）。海外机器别用国内 DNS，国内机器别只配 `1.1.1.1`。
3. **默认不自启**：`install.sh` 只安装、不 `enable`，需要时自行 `systemctl enable mihomo`。

## 文档索引

| 文档 | 解决什么问题 |
|---|---|
| [docs/install.md](docs/install.md) | 装哪个构建、二进制 / deb / rpm / Docker 怎么选 |
| [docs/dependencies.md](docs/dependencies.md) | 需要哪些依赖，各发行版安装命令，TUN 需要什么 |
| [docs/configuration.md](docs/configuration.md) | `proxy-providers` / `proxy-groups` / `dns` / `rules` 逐字段说明 |
| [docs/startup.md](docs/startup.md) | 前台、后台、systemd 三种启动方式与日志查看 |
| [docs/verification.md](docs/verification.md) | 从端口到代理出口的 6 步验证 |
| [docs/faq.md](docs/faq.md) | `dns resolve failed`、`EOF`、`illegal instruction` 等 |
| [docs/alternatives.md](docs/alternatives.md) | sing-box / Xray / Clash Verge Rev / Mihomo Party / dae / gost 对比 |

## 替代方案速览（详见 docs/alternatives.md）

| 工具 | 一句话定位 | 什么时候选它 |
|---|---|---|
| **mihomo** | Clash 订阅 + 规则分流内核，生态最全 | 你已经有 Clash 订阅 / 规则 |
| **sing-box** | 通用代理平台，单二进制、原生 TUN/VMess/VLESS/WireGuard 支持好 | 自己搭节点、跨平台统一、想要一个内核全包 |
| **Xray-core** | VLESS/Reality 生态核心 | 自建节点、需要 Reality / XTLS |
| **Clash Verge Rev / Mihomo Party** | 桌面 GUI（内置 mihomo 内核） | 桌面用户不想手写 YAML |
| **v2rayA** | Web 面板管理 Xray/v2ray | 服务器上想用浏览器点配置 |
| **gost / 3proxy** | 轻量正向代理/SOCKS 转发 | 只需要端口转发，不需要分流规则 |

## 安全与合规

- 订阅 URL 里的 `token` 等同于账号密码，**不要提交进 Git**，`config/` 下的真实配置已列入 `.gitignore`。
- `external-controller` 默认只监听 `127.0.0.1`；如需公网访问，必须设置非空 `secret` 并加防火墙。
- 本仓库仅提供软件安装与配置说明，请遵守所在地法律法规与网络使用规定，勿用于干扰他人网络或通信。

## License

MIT © 2026 contributors
