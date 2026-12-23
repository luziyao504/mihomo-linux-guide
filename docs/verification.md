# 验证

一键版：

```bash
bash scripts/verify.sh --config-dir ~/.config/mihomo
# 可选：--port 7890 --api 9090 --secret 你的secret
```

它按下面 6 步逐项检查并给出 `[PASS]/[FAIL]/[WARN]`。手动逐条核对也用同一套：

## 1. 内核已安装

```bash
command -v mihomo && mihomo -v
# 期望：/usr/local/bin/mihomo
#       Mihomo Meta v1.19.35 linux amd64 with go1.26.12 ...
```

## 2. 配置语法正确

```bash
mihomo -d ~/.config/mihomo -t
# 期望最后一行：configuration file /root/.config/mihomo/config.yaml test is successful
```

这一步只查 YAML 结构、字段类型、规则语法，**不验证订阅 URL 是否可拉取**。

## 3. 进程在运行

```bash
pgrep -a mihomo
systemctl is-active mihomo        # 用 systemd 时，期望 active
```

## 4. 端口已监听

```bash
ss -lntp | grep -E ':7890|:9090'
# 期望两行：
# LISTEN ... 127.0.0.1:9090 ... users:(("mihomo",...))
# LISTEN ... *:7890       ... users:(("mihomo",...))
```

7890 没起来先看日志——最常见是配置里 `mixed-port` 被占或 `-d` 目录不对。

## 5. 订阅已加载出节点

```bash
# 看 mihomo 启动日志里有没有 "Start initial provider sub1" 之后无报错
journalctl -u mihomo -n 30 --no-pager | grep -i provider

# 用 API 看 provider 名称、类型、节点数与健康状态
curl -s -H "Authorization: Bearer $SECRET" http://127.0.0.1:9090/providers/proxies | python3 -m json.tool | head -30

# 只数节点
curl -s http://127.0.0.1:9090/providers/proxies | python3 -c 'import sys,json; d=json.load(sys.stdin)["providers"]; print(sum(len(v.get("proxies") or []) for v in d.values()))'

# 确认磁盘上已有缓存文件
ls -l ~/.config/mihomo/providers/
```

期望：缓存文件存在且非空；节点数 > 0（本仓库示例订阅场景实测 40+）。

**检查策略组默认选中项**（踩坑高发区）：

```bash
curl -s http://127.0.0.1:9090/proxies/PROXY | python3 -c 'import sys,json; d=json.load(sys.stdin); print("now:", d["now"]); print("total:", len(d["all"]))'
# 期望 now: AUTO（或某个真实节点），而不是 "剩余流量：xx GB" 这类占位行
```

## 6. 代理能出网

```bash
# 204 是 gstatic 的标准返回，专门用来测连通
curl -s -m 12 -x http://127.0.0.1:7890 -o /dev/null -w '%{http_code}\n' https://www.gstatic.com/generate_204
# 期望：204

# 顺便对比直连
curl -s -m 6 -o /dev/null -w 'direct=%{http_code}\n' https://www.google.com       # 常为 000（不通）
curl -s -m 12 -x http://127.0.0.1:7890 -o /dev/null -w 'proxy=%{http_code}\n' https://www.google.com  # 302/200 都算通
```

`google.com` 返回 302 是跳到地区域名，**算成功**；只看 `generate_204` 是否 204 最干净。

## 加分项：确认出口 IP 与节点一致

```bash
curl -s -x http://127.0.0.1:7890 --max-time 12 https://api.ipify.org; echo
# 与本机直连出口对比
curl -s --max-time 8 https://api.ipify.org; echo
```

两个 IP 不同说明流量确实走了代理；若相同说明命中了 `DIRECT` 规则（检查 `rules` 是否 `MATCH,PROXY`、是否选中了信息节点）。

## 加分项：查看实时连接与日志级别

```bash
# 当前连接
curl -s http://127.0.0.1:9090/connections | python3 -m json.tool | head -20

# 把日志调成 debug 再复现问题
sed -i 's/^log-level:.*/log-level: debug/' ~/.config/mihomo/config.yaml
systemctl restart mihomo && journalctl -u mihomo -f
```

## 面板（可选）

`http://127.0.0.1:9090/ui` 需要配置目录里有 `ui/` 前端文件或 `external-ui` 指向；没装 UI 时访问 404 属正常，API 本身可用。远程查看建议用 SSH 端口转发：`ssh -L 9090:127.0.0.1:9090 root@host` 再本地访问。

## 结果对照表

| 现象 | 结论 | 下一步 |
|---|---|---|
| 6 项全 PASS | 部署完成 | 在应用侧设置 `http_proxy=http://127.0.0.1:7890` |
| 5 步节点数 = 0 | 订阅未加载 | 看 [faq.md](faq.md) 的 `dns resolve failed` 与 403/EOF |
| 5 步节点数正常但 6 步失败 | 节点不可用或策略组选中占位节点 | 查 `PROXY.now`、`exclude-filter`、测单节点延迟 |
| 4 步 7890 未监听 | 启动阶段就失败 | `journalctl -u mihomo -n 50` 找 `error` |
