# mihomo-pilot

为 macOS ClashX Meta 合并多个订阅、检测节点并生成 Mihomo 配置。用 `sub` 独立管理订阅，`build` 写出经过内核校验的 YAML，`sync` 将同样的配置加载到运行中的 ClashX Meta。

## 从源码安装

需要 npm、Ruby 2.6 或更新版本、系统 curl，以及已安装内核的 ClashX Meta。npm 直接安装可执行的 Ruby 脚本，无需构建或安装 Ruby gem。在项目目录执行：

```sh
npm install --global .
mihomo-pilot --version
mihomo-pilot --help
```

也可以直接运行 `./bin/mihomo-pilot`。安装只增加 `mihomo-pilot` 命令，原有 `clash_merge` 快捷命令可以继续使用。

## 中文交互菜单

在终端输入 `mihomo-pilot` 打开菜单。宽终端左栏显示主菜单，右栏随选择预览子菜单。按 → 进入右栏，上下选择、回车确认；← 返回左栏，Esc 退出当前菜单，首页按 q 退出。窄窗口或简易终端显示编号菜单。首次使用默认选中「添加第一个订阅」，输入名称后粘贴地址，地址输入时隐藏。保存后按回车，首页默认选中「预演并检查配置」。预演成功后可在五分钟内选择「应用这份预演配置」，直接加载刚刚校验的内容；也可以选择「重新检测并同步」。加载后均会向控制器核对策略组。以后打开菜单，默认选中「立即同步到 ClashX」。

菜单还支持修改订阅、维护代理域名、导出 YAML、查看订阅缓存及菜单和命令行共用的最近一次运行结果。「设置与诊断」可以检查控制器连接，修改或恢复菜单使用的内核、工作目录和数据目录。路径偏好保存在 `~/.config/mihomo-pilot/menu-settings.json`。已有带参数命令继续使用各自的参数和默认路径。无参数且输入或输出重定向时显示命令帮助。

## 第一次设置专用分组

以「让 chat.example.org 走自己的 AI 线路」为例：

1. 打开「管理策略组 → 新建策略组」，取名「我的 AI」。初始的 `Ai` 组默认使用日本出口与 ChatGPT 探测，也可以编辑。
2. 选择线路策略。想让第一条可用线路优先，选「故障切换」；想优先低延迟，选「自动测速」；想在客户端自己选线路，选「手动选择」。
3. 选择成员来源。「日本 Ai 候选」会在每次生成时自动更新，也可以使用所有普通可用节点、按名称关键字匹配，或先预演再从检测结果中逐个指定成员及顺序。没有可用成员的组会临时使用 REJECT，其他组照常工作。
4. 输入 `chat.example.org`，确认绑定并保存。域名规则也覆盖其子域名。多个组绑定父子域名时，更具体的域名优先。51talk 与私网规则优先于自定义组，自定义组绑定优先于通用 Ai 和普通代理域名清单。
5. 返回首页预演。查看新增和移除的节点、分组、规则以及 Ai 首选，再选择同步。如果重检得到不同配置，菜单会再次请求确认。

「管理域名分流 → 查询域名会走哪一组」可以分别查看待生成规则和工作目录中的已同步规则。需要外部规则集或 IP 才能判定的结果会标出不确定性。

在预演结果选择「查看节点结果」，可按连通性、Ai 入选状态或关键字筛选，查看单节点的探测次数、延迟、出口国家及风险分。「查看最近结果与缓存」也能重新打开最近一次检测详情。

成功加载不同配置后，程序在工作目录以 0600 权限保存一份 `.offerpilot.previous.yaml`。进入「查看最近结果与缓存 → 回退到上一份配置」，确认后会再次校验、加载并核对策略组。首次同步前没有旧配置时不会生成备份。回退只替换加载的配置，订阅及分组设置仍可继续编辑。备份与导出的配置一样包含节点凭据。

## 管理订阅

每台设备的默认数据目录为 `~/.config/mihomo-pilot/`。首次添加会创建清单。新增和编辑时按提示输入地址，列表只显示名称。编辑保留原名称并替换地址；删除和修改在下一次构建或同步时生效。

```sh
mihomo-pilot sub add 我的订阅
mihomo-pilot sub list
mihomo-pilot sub edit 我的订阅
mihomo-pilot sub remove 我的订阅
```

已有用户可以一次性复制旧目录的 subscriptions.json、可选 base.yaml、proxy-domains.json、proxycheck.key 和 cache 到新目录。两套工具随后各自维护数据。如果两者都针对同一 ClashX Meta 使用 sync，两者会写入同一个 offerpilot.yaml，CLI 使用兼容锁避免并发写入。

## 构建与同步

```sh
mihomo-pilot build -o ~/Desktop/profile.yaml
mihomo-pilot sync --dry-run
mihomo-pilot sync
```

- **build** 默认写入当前目录的 `profile.yaml`，已有同名文件会被原子替换。测速使用单独的临时内核，不需要运行 ClashX Meta 的控制器。请将导出文件视作凭据保管。
- **sync --dry-run** 会访问订阅、测速、更新缓存并执行内核校验，输出 Ai 首选。它跳过写入最终配置与控制器重载。
- **sync** 先校验、检查控制器，再替换 `~/.config/clash.meta/offerpilot.yaml`。重载后核对每个组的成员与顺序，保留控制器的有效选择。重载或核对失败会尝试恢复并重载上一个目标文件。首次同步没有旧目标文件时，可能需要在客户端重新选择原配置。

## 新安装或独立配置

也可以直接在状态目录创建 `subscriptions.json`，格式如下。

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

每次生成时先拉取已登记的来源。拉取失败时保留上一次下载的缓存并重新检测其中的节点，缓存没有七天期限。没有缓存的来源跳过。服务商成功返回空节点列表，则用空列表更新缓存。删除订阅后不会再读取该来源的缓存。

在线和缓存节点都必须通过本轮普通 HTTP 204 检测才会出现在配置中。启用「日本 Ai 候选」的分组还要求名称匹配日本、实测出口为 JP，且至少一次 ChatGPT 探测成功；按成功率、相对延迟和 IP 信誉排序。没有此类分组时跳过 ChatGPT 探测。信誉服务不可用只会影响信誉信息及需要确认出口国家的筛选。

如果全部节点都不可用，同步会加载不含订阅节点的配置，并保留上一份不同配置供回退。无成员的组使用 `REJECT`。显式配置的 `DIRECT` 成员和直连规则仍然有效。订阅读取、探测完成后，最终配置必须通过内核校验、控制器加载和分组核对。控制器离线或内核无法运行时，程序无法更改 Clash 正在使用的配置。

### 编辑分组和路由

在「管理策略组」可以新增、改名、删除和编辑所有组，包括初始的 Proxies、自动切换、Ai、Final。每组均可选择手动、故障切换或自动测速。动态成员来源可选普通可用节点、日本 Ai 候选、关键字、上次检测中指定的成员，也可只使用引用成员。引用成员可包含其他组、DIRECT 和 REJECT，按选择顺序排在动态节点前面。分组循环引用不能保存。自动测速和故障切换组可以编辑组内探测 URL、间隔、超时和期望状态码。

「接管默认规则」将海外及额外代理域名、通用 Ai 或最终 MATCH 指向选定分组。改名时引用与规则会跟随。删除分组会移除该组绑定的域名和其他组对它的引用；尚未转交的默认规则转为 REJECT。可随时让另一组接管。首次编辑会把初始分组和已有 `groups.json` 自定义组一并保存到 `policies.json`，保留旧文件。

「管理域名分流 → 管理直连与拒绝规则」可新增、修改和删除域名后缀或关键字规则，包括初始的 51talk 直连规则。这个清单优先于其他规则；后缀优先于关键字，子域名优先于父域名。保存前可查看域名重叠提示，保存后可查询完整匹配顺序。

### 预演、状态与定时同步

菜单的「应用这份预演配置」仅在当前菜单会话内有效。五分钟过期，或订阅清单、分组、域名、模板、内核或目标配置变化时，需要重新预演。预演会列出变化的基础配置项（例如 dns、mixed-port、rule-providers），不展示密钥或订阅地址。「重新检测并同步」依然会再次拉取订阅和测速。命令行的 `sync --dry-run` 只预演，不保留可应用的候选配置。

```sh
mihomo-pilot status
mihomo-pilot status --json
mihomo-pilot schedule install --minutes 60
mihomo-pilot schedule status
mihomo-pilot schedule remove
```

状态按数据目录保存，显示最近成功加载时间、最近一次运行结果、各来源是在线、使用缓存还是缺失，以及失败原因。`status` 和 `schedule install` 优先使用显式路径参数，其次使用菜单保存的路径。其他已有命令保留各自默认路径。定时同步由当前用户的 macOS LaunchAgent 执行，需要登录且 ClashX 控制器可用，安装软件本身不会创建任务。安装时记录内核、路径、控制器端口和间隔，不将密钥写入任务文件。如果控制器要求密钥，可将密钥保存在数据目录的 `controller.key`（建议权限 0600），或为任务进程提供 `OFFERPILOT_API_SECRET`。仅在当前终端导出的变量不会自动传入 launchd。需要改间隔或路径时先 remove 再 install。

## 打包

`npm pack --dry-run` 查看清单，`npm pack` 生成可安装的 tarball。发布清单仅包含 CLI、运行所需的 Ruby 文件、公开基础模板、README 和包元数据。首版支持 macOS ClashX Meta；其他客户端可以自行验证导入 build 导出的 YAML。

## 用 Git 标签发布到 npm

将版本变更合入 main 后，推送与 package.json 版本完全对应的标签，例如 v0.1.0。GitHub Actions 验证提交属于默认分支，检查 CLI 和打包清单，再通过 OIDC 发布。稳定版本使用 latest，预发布版本使用 next。

npm 的 Trusted Publisher 配置为 GitHub 用户 linlangli、仓库 mihomo-pilot、工作流 publish.yml、环境 npm-production。

## 验证

`ruby test/policies.rb` 运行不依赖网络的策略测试。`MIHOMO_CORE=/path/to/mihomo ruby test/menu_flow.rb` 用临时目录、本地订阅服务和真实内核验证交互菜单、缓存重测、预演、加载和回退。推送 main、提交 PR 以及发版时都会运行这些测试。
