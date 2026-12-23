# mihomo · Linux Deployment Guide (URL Subscription Edition)

**English** | [简体中文](README.md)

A copy-paste-ready, reproducible set of **install / configure / run / verify** docs and scripts for **mihomo (formerly Clash Meta kernel)** on Linux.
It focuses on the most common workflow: **importing nodes from a subscription URL** (`proxy-providers`), and compares Linux-friendly alternatives.

> Targets mihomo **v1.19.x** (validated on v1.19.35). Works on Ubuntu / Debian / Fedora / Arch and other mainstream distros.

## Repository Layout

```
mihomo-linux-guide/
├── README.md / README.en.md       # Project overview (Chinese / English)
├── LICENSE                        # MIT
├── .gitignore / .gitattributes / Makefile
├── config/
│   ├── config.example.yaml        # Full example: URL subscription + two proxy groups + DNS
│   ├── config.minimal.yaml        # Minimal: URL subscription only
│   └── config.file-provider.yaml  # Offline: local file provider (curl + type: file)
├── systemd/
│   └── mihomo.service             # systemd unit template (autostart NOT enabled by default)
├── scripts/
│   ├── install.sh                 # Arch-aware installer (binary + optional systemd unit)
│   ├── uninstall.sh               # Uninstaller
│   ├── verify.sh                  # Six-step self check
│   └── update-subscription.sh     # Refresh subscription for offline mode
├── docs/
│   ├── install.md                 # Binary / deb / rpm / Docker + arch matrix
│   ├── dependencies.md            # Dependencies and per-distro commands
│   ├── configuration.md           # Field-by-field guide to URL subscription config
│   ├── startup.md                 # Foreground / systemd / nohup / Docker
│   ├── verification.md            # Verification checklist and troubleshooting
│   ├── faq.md                     # Common errors and fixes
│   └── alternatives.md            # sing-box / Xray / Clash Verge Rev / dae / gost …
└── .github/workflows/ci.yml       # CI: YAML lint + shell syntax check
```

> Documents under `docs/` are written in Chinese (primary language of this project); the English overview here mirrors `README.md`.

## Quick Start

```bash
git clone https://github.com/luziyao504/mihomo-linux-guide.git
cd mihomo-linux-guide

# 1) Install the core (no autostart by default; pass --enable-service to register it)
sudo bash scripts/install.sh

# 2) Put your config in place and fill in your subscription URL
sudo cp config/config.example.yaml ~/.config/mihomo/config.yaml
sudo nano ~/.config/mihomo/config.yaml        # replace the url: line

# 3) Validate -> start -> verify
mihomo -d ~/.config/mihomo -t
sudo systemctl start mihomo                    # or: mihomo -d ~/.config/mihomo
sudo bash scripts/verify.sh
```

## Three Rules That Matter

1. **The subscription must be Clash-format YAML** (top-level `proxies:`). `proxy-providers` does not understand base64 / v2ray links — convert them first.
2. **DNS causes ~90% of failures here.** Use plain IP or DoH for `nameserver`, always set `default-nameserver` (bootstrap) and `proxy-server-nameserver` (resolves provider/node hostnames directly). Overseas hosts should not use mainland DNS; mainland hosts should not rely on `1.1.1.1` alone.
3. **No autostart by default.** `install.sh` installs and writes the unit but never `enable`s it; run `systemctl enable mihomo` yourself if you want it on boot.

## Documentation Index (Chinese)

| Doc | What it answers |
|---|---|
| [docs/install.md](docs/install.md) | Which build to pick; binary vs deb vs rpm vs Docker |
| [docs/dependencies.md](docs/dependencies.md) | Required packages, per-distro install commands, TUN prerequisites |
| [docs/configuration.md](docs/configuration.md) | `proxy-providers`, `proxy-groups`, `dns`, `rules` explained field by field |
| [docs/startup.md](docs/startup.md) | Foreground, systemd, background, Docker; log viewing; proxy env vars |
| [docs/verification.md](docs/verification.md) | Six-step verification from port listening to egress IP |
| [docs/faq.md](docs/faq.md) | `dns resolve failed`, `EOF`, 403, `illegal instruction`, IPv6 unreachable … |
| [docs/alternatives.md](docs/alternatives.md) | Comparison of sing-box, Xray-core, Clash Verge Rev, Mihomo Party, v2rayA, dae, gost, 3proxy |

## Alternatives at a Glance

| Tool | Positioning | Pick it when |
|---|---|---|
| **mihomo** | Clash subscription + rule-based routing kernel, largest ecosystem | You already have a Clash subscription / rules |
| **sing-box** | Universal proxy platform, single binary, first-class TUN and multi-protocol support | You run your own nodes and want one kernel for everything |
| **Xray-core** | Core of the VLESS / Reality ecosystem | Self-hosted nodes, Reality / XTLS needed |
| **Clash Verge Rev / Mihomo Party** | Desktop GUIs embedding the mihomo kernel | Desktop users who prefer clicking over writing YAML |
| **v2rayA** | Web panel managing Xray/v2ray | You want browser-based management on a server |
| **gost / 3proxy** | Lightweight forward proxies | You only need port forwarding or a plain egress proxy |

## Security & Compliance

- The `token` inside a subscription URL is a credential. **Never commit real configs** — `config.yaml` and `providers/` are already ignored by `.gitignore`.
- `external-controller` listens on `127.0.0.1` by default. If you expose it, set a non-empty `secret` and restrict access with a firewall.
- This repository only documents installation and configuration of open-source software. Follow the laws and network regulations of your jurisdiction; do not use it to disrupt others' networks or communications.

## License

MIT © 2026 contributors
