# 安装

mihomo 在 Linux 上有四种装法。**先看你的架构和指令集**：

```bash
uname -m            # x86_64 -> amd64；aarch64 -> arm64；armv7l -> armv7
grep -o -m1 -E 'avx2|sse4_2' /proc/cpuinfo | sort -u   # 有 avx2 可用 amd64-v3；否则用 v1
```

| 构建名 | 适用 CPU | 说明 |
|---|---|---|
| `linux-amd64-v1` | 所有 x86-64 | **默认选它**，兼容性最好 |
| `linux-amd64-v2` | 需 SSE4.2 + POPCNT | 老至强可能没有 |
| `linux-amd64-v3` | 需 AVX2 | 2013 年后的主流 CPU；跑不起来会 `illegal instruction`，换 v1 |
| `linux-arm64` | 64 位 ARM | 树莓派 4/5、ARM 云主机 |
| `linux-armv7` | 32 位 ARM | 旧盒子、路由器 |
| `linux-386` / `riscv64` / `loong64-abi1|abi2` / `s390x` / `mips*` | 对应架构 | 少见平台，按文件名挑 |

> v1.19.12 起，旧的 `amd64`、`amd64-compatible` 无等级命名被标记弃用，改为明确写 `v1/v2/v3`。
> 文件名格式：`mihomo-linux-<架构[-等级]>-v<版本>.gz`，同名的还有 `.deb` / `.rpm` / `.pkg.tar.zst`。

---

## 方式 1：脚本安装（推荐，一条命令）

```bash
sudo bash scripts/install.sh                 # 装二进制 + 写 systemd 单元，但不自启
sudo bash scripts/install.sh --enable-service # 装完顺便 enable + 启动
```

可选参数：

| 参数 | 作用 |
|---|---|
| `--version 1.19.35` | 指定版本；缺省取 GitHub 最新 release |
| `--variant v1\|v2\|v3` | amd64 指令集等级，默认 `v1` |
| `--config-dir /etc/mihomo` | 配置目录，默认 `$HOME/.config/mihomo` |
| `--enable-service` | 注册并启动 systemd（不自启是默认行为） |
| `--no-unit` | 不写 systemd 单元文件 |

## 方式 2：手动安装二进制

```bash
VER=1.19.35
BUILD=amd64-v1            # 按上表替换

curl -fL -o /tmp/mihomo.gz \
  "https://github.com/MetaCubeX/mihomo/releases/download/v${VER}/mihomo-linux-${BUILD}-v${VER}.gz"
gzip -dc /tmp/mihomo.gz > /tmp/mihomo
sudo install -m 0755 /tmp/mihomo /usr/local/bin/mihomo
mihomo -v
```

`curl` 不通时换 `wget -O /tmp/mihomo.gz <同一 URL>`。

## 方式 3：deb / rpm / 包管理器

安装包（由 fpm 打包）会放这些文件，**并且自带 systemd 服务与一份默认配置**：

| 路径 | 内容 |
|---|---|
| `/usr/bin/mihomo` | 可执行文件 |
| `/etc/mihomo/config.yaml` | 示例配置（只有 `mixed-port: 7890` + fake-ip + `MATCH,DIRECT`），标记为 config-file，升级不覆盖 |
| `/usr/lib/systemd/system/mihomo.service`、`mihomo@.service` | 服务单元 |

```bash
# Debian / Ubuntu
VER=1.19.35
curl -fLO "https://github.com/MetaCubeX/mihomo/releases/download/v${VER}/mihomo-linux-amd64-v1-v${VER}.deb"
sudo apt install ./mihomo-linux-amd64-v1-v${VER}.deb     # 用 ./，apt 才会顺带装依赖

# Fedora / RHEL / openSUSE
sudo dnf install ./mihomo-linux-amd64-v1-v1.19.35.rpm

# Arch Linux
yay -S mihomo
# 或下载 .pkg.tar.zst 后： sudo pacman -U mihomo-linux-amd64-v1-1.19.35.pkg.tar.zst
```

> 用包管理器装完**默认看起来"能启动"但没节点**——记得把 `/etc/mihomo/config.yaml` 换成你的订阅配置（见 [configuration.md](configuration.md)）。

## 方式 4：Docker / Homebrew / Go

```bash
# Docker
docker run -d --name mihomo \
  -v ~/.config/mihomo:/root/.config/mihomo \
  -p 7890:7890 -p 9090:9090 \
  metacubex/mihomo:latest

# Homebrew on Linux
brew install mihomo

# Go
go install github.com/MetaCubeX/mihomo@latest
```

Docker 下注意 `-d` 的工作目录是 `/root/.config/mihomo`，宿主机挂载进去的 `config.yaml` 必须放在该目录根下。

---

## 验证安装

```bash
mihomo -v                       # Mihomo Meta v1.19.35 linux amd64 with go1.26.12 ...
mihomo -d ~/.config/mihomo -t   # configuration file ... test is successful
```

`-t` 只校验配置不启动；`-v` 兼看版本与构建信息。

## 升级与回滚

```bash
sudo bash scripts/install.sh --version 1.19.35          # 覆盖二进制，配置不动
mihomo -v                                              # 确认版本
```

回滚即用旧版本号再跑一遍 `install.sh --version`；配置文件不受影响。思源：`docs/faq.md` 里有升级后无法启动的排查顺序。

## 卸载

```bash
sudo bash scripts/uninstall.sh          # 停服务 + 删单元 + 删二进制，保留配置
sudo bash scripts/uninstall.sh --purge  # 连配置一起删
```
