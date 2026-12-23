# 启动与进程管理

mihomo 只有一种运行本质：**`mihomo -d <配置目录>`**，把配置目录作为工作目录加载 `config.yaml`。
差别只在"谁来托管它"。

## 常用参数

```bash
mihomo -h
mihomo -v            # 打印版本与构建信息
mihomo -d DIR        # 指定配置/工作目录（推荐始终显式给）
mihomo -f FILE       # 单独指定配置文件路径（可替代 -d 下的默认 config.yaml）
mihomo -t            # 只校验配置不启动；成功输出 configuration file ... test is successful
```

也可以用环境变量 `CLASH_HOME_DIR` 代替 `-d`。

## 方式 1：前台运行（调试用）

```bash
mihomo -d ~/.config/mihomo
```

日志直接打屏幕，`Ctrl-C` 退出。适合第一次跑通时盯错误；看到下面三行即成功：

```
RESTful API listening at: 127.0.0.1:9090
Mixed(http+socks) proxy listening at: [::]:7890
Start initial provider sub1
```

## 方式 2：systemd（生产推荐，默认不自启）

`install.sh` 会把 [`systemd/mihomo.service`](../systemd/mihomo.service) 写入 `/etc/systemd/system/mihomo.service`，并把 `ExecStart` 里的配置目录替换为你传入的 `--config-dir`。**默认不 `enable`**。

```bash
# 手动启停（当前会话有效，重启后不自动起）
sudo systemctl start mihomo
sudo systemctl stop mihomo
sudo systemctl restart mihomo          # 改完 config.yaml 后
sudo systemctl status mihomo --no-pager

# 看日志：最近 50 行 / 实时跟随
journalctl -u mihomo -n 50 --no-pager
journalctl -u mihomo -f

# 需要开机自启时才执行（可随时撤销）
sudo systemctl enable mihomo
sudo systemctl disable mihomo
```

> WSL 说明：WSL 里的 systemd 随发行版实例启动，Windows 重启后若没进过该实例，服务不会运行；需要时 `wsl -d <distro> -u root systemctl start mihomo`。

## 方式 3：nohup 后台（没有 systemd 的环境，如容器）

```bash
mkdir -p ~/.config/mihomo
nohup mihomo -d ~/.config/mihomo > ~/.config/mihomo/mihomo.log 2>&1 &
echo $! > ~/.config/mihomo/mihomo.pid
tail -f ~/.config/mihomo/mihomo.log

# 停止
kill "$(cat ~/.config/mihomo/mihomo.pid)"
# 热重载配置（部分字段）
kill -HUP "$(cat ~/.config/mihomo/mihomo.pid)"
```

## 方式 4：Docker

```bash
docker run -d --name mihomo \
  --restart unless-stopped \
  -v ~/.config/mihomo:/root/.config/mihomo \
  -p 7890:7890 -p 9090:9090 \
  metacubex/mihomo:latest

docker logs -f mihomo
docker restart mihomo
```

容器内工作目录固定为 `/root/.config/mihomo`，`config.yaml` 必须在该目录下；`path: ./providers/...` 也会落在挂载目录里。

## 让命令行程序走代理

mihomo 只负责在 7890 提供入口，**不会自动接管系统流量**。按需选择：

```bash
# 只给单条命令
curl -x http://127.0.0.1:7890 https://www.gstatic.com/generate_204 -I

# 当前 shell 会话（Git Bash / bash / zsh）
export http_proxy=http://127.0.0.1:7890
export https_proxy=http://127.0.0.1:7890
export all_proxy=socks5://127.0.0.1:7890

# 写入 profile 永久生效
echo 'export http_proxy=http://127.0.0.1:7890 https_proxy=http://127.0.0.1:7890' >> ~/.bashrc

# git / apt / pip 各自配置
git config --global http.proxy http://127.0.0.1:7890
sudo apt -o Acquire::http::Proxy=http://127.0.0.1:7890 update
pip install --proxy http://127.0.0.1:7890 <pkg>
```

> 注意：`sudo` 默认会清空环境变量，`sudo curl` 不会继承 `http_proxy`；要用 `sudo -E` 或直接把 `-x` 写进命令。

## 想全局接管（可选，风险自负）

把 `tun.enable: true` 写进配置，需要 root、`/dev/net/tun` 与 `CAP_NET_ADMIN`；Windows 侧的 Clash Verge Rev 在 Linux/WSL 上开 TUN 的兼容性比裸内核好。非必要不建议在服务器上开 TUN，用 7890 显式代理足够稳。
