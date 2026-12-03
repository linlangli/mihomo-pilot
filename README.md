# mihomo-pilot

为 macOS ClashX Meta 合并多个订阅、检测节点并生成 Mihomo 配置。首版提供两个命令：`build` 写出经过内核校验的 YAML，`sync` 将同样的配置加载到运行中的 ClashX Meta。

## 从源码安装

需要 npm、Ruby 2.6 或更新版本、系统 curl，以及已安装内核的 ClashX Meta。npm 直接安装可执行的 Ruby 脚本，无需构建或安装 Ruby gem。在项目目录执行：

```sh
npm install --global .
mihomo-pilot --version
mihomo-pilot --help
```

也可以直接运行 `./bin/mihomo-pilot`。安装只增加 `mihomo-pilot` 命令，原有 `clash_merge` 快捷命令可以继续使用。

## 本机已有 clash-cli

默认从 `~/.config/clash.meta/scripts/clash-cli/` 读取现有的 `subscriptions.json`、`base.yaml`、可选的 `proxy-domains.json` 和 `proxycheck.key`。两套命令共用这份清单、缓存和同步锁；用原工具管理订阅后，新 CLI 下次运行即可读到。

```sh
mihomo-pilot build -o ~/Desktop/profile.yaml
mihomo-pilot sync --dry-run
mihomo-pilot sync
```

- **build** 默认写入当前目录的 `profile.yaml`，已有同名文件会被原子替换。测速使用单独的临时内核，不需要运行 ClashX Meta 的控制器。请将导出文件视作凭据保管。
- **sync --dry-run** 会访问订阅、测速、更新缓存并执行内核校验，输出 Ai 首选。它跳过写入最终配置与控制器重载。
- **sync** 先校验、检查控制器，再替换 `~/.config/clash.meta/offerpilot.yaml`。重载后核对「自动切换」成员、Ai 排序并将 Final 选为 DIRECT。重载或核对失败会尝试恢复并重载上一个目标文件。首次同步没有旧目标文件时，可能需要在客户端重新选择原配置。

## 新安装或独立配置

没有旧清单时，默认为 `~/.config/mihomo-pilot/`。在这个目录创建 `subscriptions.json`，将示例地址替换为自己的 Clash YAML 订阅：

```json
[
  {"name": "我的订阅", "url": "https://example.com/my-subscription"}
]
```

建议目录权限为 700，清单和密钥文件为 600。程序依次尝试内核版本 UA 和 clash.meta UA，要求订阅能返回带 proxies 数组的 YAML。内置基础模板包含国内和海外分流所需的公开规则源，首次使用需要能够下载规则。可放置自己的 base.yaml 覆盖模板，保留模板中 rules 所引用的 rule-providers；程序会重建 proxies、proxy-groups 和 rules。控制器地址、端口、DNS 等运行设置来自基础配置，首次同步前可先 build 检查。

| 设置 | 用法 |
| --- | --- |
| 内核路径 | `--core /path/to/mihomo`，默认使用 ClashX Meta 安装的私有内核 |
| 内核工作目录 | `--home DIR`，默认 ~/.config/clash.meta；决定规则文件位置和 sync 目标 |
| 配置与缓存目录 | `--state-dir DIR`，显式选择清单、模板、域名、密钥和缓存 |
| 控制器 | sync 默认连接 127.0.0.1:9090，可设 OFFERPILOT_API_PORT 和 OFFERPILOT_API_SECRET。请确保基础配置的 external-controller 与 secret 和运行的内核一致 |
| IP 信誉 | 从 PROXYCHECK_API_KEY 或状态目录的 proxycheck.key 读取密钥。将实测出口 IP 去重后发送到 proxycheck.io，有效评分缓存 24 小时 |
| 额外代理域名 | 在状态目录的 proxy-domains.json 写入 JSON 数组，例如 `["example.org"]` |

## 节点与策略

节点以「订阅名 | 节点名【纯净度】」显示。普通节点通过 HTTP 204 检测后进入「自动切换」。Ai 只考虑名称匹配日本、出口确认为 JP、且至少一次 ChatGPT 探测成功的节点；按三次探测成功率（50%）、相对延迟（20%）、IP 信誉（30%）排序，以 fallback 方式选用。51talk 固定直连，国内规则走直连，已知海外规则走 Proxies，Final 默认直连。

订阅离线时可使用七天内的订阅缓存，缓存节点仍须重新检测。没有普通可用节点或没有合格日本 Ai 节点都会停止生成。首次运行若信誉服务不可达且没有可用缓存，出口国家可能无法确认。测速和排名反映执行命令的机器与当时的网络。

## 打包

`npm pack --dry-run` 查看清单，`npm pack` 生成可安装的 tarball。发布清单仅包含 CLI、公开基础模板、README 和包元数据。首版支持 macOS ClashX Meta；其他客户端可以自行验证导入 build 导出的 YAML。

## 用 Git 标签发布到 npm

将版本变更合入 main 后，推送与 package.json 版本完全对应的标签，例如 v0.1.0。GitHub Actions 验证提交属于默认分支，检查 CLI 和打包清单，再通过 OIDC 发布。稳定版本使用 latest，预发布版本使用 next。

npm 的 Trusted Publisher 配置为 GitHub 用户 linlangli、仓库 mihomo-pilot、工作流 publish.yml、环境 npm-production。
