# 订阅发布服务

生产域名为 `mihomo.offerpilot.life`。域名的 A 记录指向分发服务器。服务使用 Python 3 标准库，只监听服务器本机的 `127.0.0.1:8765`，由 HTTPS 反向代理对外提供访问。

可用以下命令生成管理密钥。将输出保存在服务器的私有环境配置中，变量名为 `PILOT_SUBSCRIPTION_ADMIN_KEY`。同一个密钥用于客户端的「配置订阅服务器」。

```sh
python3 -c 'import secrets; print(secrets.token_urlsafe(32))'
```

以专用低权限账号运行以下命令，并让系统服务管理器在重启后自动启动。该账号需要对数据目录有读写权限。

```sh
python3 /opt/mihomo-pilot/server/subscriptions.py --data-dir /var/lib/mihomo-pilot
```

使用 Caddy 时，可为该域名单独配置站点。请保持这个站点的访问日志关闭，订阅路径含有下载令牌。

```caddy
mihomo.offerpilot.life {
    reverse_proxy 127.0.0.1:8765
}
```

发布的 YAML、地址和下载令牌保存在数据目录的 SQLite 数据库。把数据库备份视为凭据。更换服务端管理密钥后更新 CLI 中的密钥即可，已发布的下载链接继续有效。删除地址只撤销该链接后续的下载权限。

部署完成后，在 CLI 打开「订阅地址管理 → 配置订阅服务器」，填入实际 HTTPS 根地址和管理密钥。然后生成一个地址，从客户端导入并验证下载和刷新。

## 生产部署

`mihomo.offerpilot.life` 的公网 443 由 Nginx stream 做 SNI 分流。在 `map $ssl_preread_server_name $backend` 中添加 `mihomo.offerpilot.life 127.0.0.1:8453;`；独立站点配置见 `deploy/mihomo.offerpilot.life.conf`。它在 80 端口提供 ACME webroot，并把其他 HTTP 请求重定向到 HTTPS。证书由 Certbot 续期，部署钩子热加载 Nginx。

systemd 单元见 `deploy/mihomo-pilot-subscriptions.service`。后端监听回环 8765，管理密钥在 `/etc/mihomo-pilot-subscriptions/admin.env`，数据库由 StateDirectory 管理。更新后端后重启此单元；保留密钥和数据库即可继续使用已有链接。
