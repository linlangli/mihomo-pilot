# 订阅发布服务

域名占位为 `subscriptions.example.invalid`。部署时将它替换为实际域名，并让 DNS 指向服务器。服务使用 Python 3 标准库，只监听服务器本机的 `127.0.0.1:8765`，由 HTTPS 反向代理对外提供访问。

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
subscriptions.example.invalid {
    reverse_proxy 127.0.0.1:8765
}
```

发布的 YAML、地址和下载令牌保存在数据目录的 SQLite 数据库。把数据库备份视为凭据。更换服务端管理密钥后更新 CLI 中的密钥即可，已发布的下载链接继续有效。删除地址只撤销该链接后续的下载权限。

部署完成后，在 CLI 打开「订阅地址管理 → 配置订阅服务器」，填入实际 HTTPS 根地址和管理密钥。然后生成一个地址，从客户端导入并验证下载和刷新。
