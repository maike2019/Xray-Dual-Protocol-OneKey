# Changelog

## [2.1.7-dev] - 2026-12-06 — Nginx 静态伪装网站与 WebGL 流体背景

### Added
- 为 WS-Nginx（1/7）和 XHTTP-Nginx（7/7）增加共用的原创静态技术主题首页，采用经审查、移除追踪与外部链接的 WebGL Fluid Simulation 流体引擎。
- 网站由本地 HTML、CSS、JavaScript 构成，不需要 PHP、数据库、CMS、后台、第三方 CDN、远程字体或统计服务；流体引擎基于 PavelDoGreat 项目的 MIT 许可代码，并保留第三方许可声明。
- 移除上游流体项目中的 Google Analytics、移动应用推广、远程社交/应用链接和 dat.GUI 依赖；增加 WebGL 不可用时的静态页面回退。
- Nginx 首页、CSS 和 JavaScript 使用精确路径匹配；未知路径仍返回 404，WS/XHTTP 转发路径保持原样。
- 增加静态资源 Git blob SHA-1 完整性校验、部署前外部请求特征检查、暂存目录替换及失败回滚、重复部署跳过机制、root 所有权及只读文件权限；重新运行脚本时自动迁移已有 Nginx 前置安装。
- 增加 CSP、X-Content-Type-Options、X-Frame-Options、Referrer-Policy 和 Permissions-Policy 安全响应头。
- 项目备份/恢复与健康检查纳入静态网站目录。

### Fixed
- 修复 Bash `set -u` 下 Nginx 静态资源 location 中 `$uri` 未转义导致首页配置生成中断的问题；模板现在输出原样的 Nginx 变量。
- 增加回归检查，确保 ACME、CSS 和 JavaScript 静态资源的 `try_files` 均保留 Nginx 的 `$uri` 变量。

### Security / Compatibility
- ACME HTTP-01 webroot 继续独立使用 `/var/www/xray-acme`；伪装网站部署到 `/var/www/xray-dual-site`。
- 部署遇到同名非空目录且不含项目管理标记时拒绝覆盖，避免破坏用户现有网站。
- 卸载其中一个 Nginx 前置配置时保留另一个配置所需的静态站点；没有自动删除网站文件。

### Validation
- 静态检查覆盖部署校验、Nginx 精确路由、CSP、资源无远程依赖、备份/恢复和健康检查。
- 2026-12-06 在 Debian 13 VPS 实测：WS 与 XHTTP 代理均正常；首页、CSS、JavaScript 的 HTTPS HEAD 请求均返回 HTTP/2 200，MIME 类型和安全响应头正确；未知路径返回 HTTP/2 404。
- 本次 HTTP 检查使用 `curl -kI --resolve`，可验证指定域名虚拟主机及路由响应，但 `-k` 会跳过证书链校验；跨浏览器/GPU 的 WebGL 渲染、鼠标/触屏交互和减少动态效果仍需单独目测。
- GitHub Actions Bash/静态检查不能代替浏览器渲染、证书信任链、恢复故障注入或其他客户端组合的实际验收。

## [2.1.6-dev] - 2026-12-06 — 客户端链接输出名称统一

### Changed
- 安装结果汇总中的七种配置名称改为完整协议组合名称，内部 tag 仅保留作程序管理标识。
- 菜单 6「输出客户端链接」和菜单 7「显示二维码」统一显示相同的完整协议组合名称。
- REALITY 伪装设置示例改为 `www.calstatela.edu`，仅修改提示，不自动填入或改变实际伪装域名。
- 提取统一的协议全称映射函数，避免不同输出入口的名称不一致。

### Validation
- 静态检查覆盖七种协议全称、菜单 6/7 输出映射和 REALITY 示例域名。
- 本次仅调整展示文本和提示，不改变入站配置、客户端 URI 参数、二维码内容或安装流程；以提交后的 GitHub Actions 结果为准。


## [2.1.5-dev] - 2026-12-06 — Xray-core 更新/卸载与完整备份恢复

### Added
- Xray 高级优化菜单新增“更新 Xray-core”和“卸载 Xray-core”两项。
- 核心更新调用 XTLS 官方稳定版安装脚本，先检查更新、显示当前版本并确认；使用 `--no-update-service` 保留现有 systemd 服务定义，不自动升级预发布版。
- 核心更新前创建项目备份及核心回滚快照；更新后执行 Xray 配置测试、重启和服务 active 检查，失败时恢复旧核心与 Geo 数据并尝试恢复服务。
- 核心卸载使用官方非 purge 模式，要求输入 `UNINSTALL XRAY` 二次确认；保留项目配置、状态、证书、Nginx 路由、续期 Hook 和管理脚本。
- 备份新增 Xray 核心二进制、GeoIP/GeoSite 数据文件、systemd 主服务单元、完整 service drop-in 目录和 logrotate 规则；加入备份格式标记，兼容读取旧版配置备份。

### Changed
- 恢复功能扩展为可恢复项目配置及 Xray-core 运行环境；新格式备份可按备份时核心是否存在，同步恢复或移除核心文件。
- 恢复前快照同步覆盖核心程序、Geo 数据、完整 systemd drop-in 目录和 logrotate 规则，校验/重启失败时尝试回滚受管理文件。
- 备份范围仍不包含系统包数据库、内核、网络/防火墙规则、云厂商安全组、acme.sh 账户目录及第三方服务数据。

### Validation
- 静态检查覆盖菜单入口、官方安装器调用、严格卸载确认、核心回滚和扩展备份清单。
- Bash 语法与静态检查结果以本次提交后的 GitHub Actions 为准；更新/卸载及恢复回滚仍需在隔离 VPS 上实测。

## [2.1.4-dev] - 2026-12-06 — 默认端口调整、彩色交互与路由字段顺序

### Changed
- 调整五种直连协议的默认监听端口：TCP + REALITY + Vision 为 2053、TCP + TLS + Vision 为 2083、TCP + TLS 为 2087、XHTTP + REALITY 为 2096、XHTTP + TLS 为 8443；仍允许安装时自定义。
- REALITY 默认端口常量与各协议默认值统一管理，避免提示与实际配置不一致。
- 规范化生成配置中 `routing` 对象的字段顺序，将 `domainStrategy: IPIfNonMatch` 放在 `rules` 之前；路由规则本身的顺序与匹配行为保持不变。
- README 同步更新端口表述、REALITY 示例和 Nginx 公网端口说明。

### Added
- 启用终端彩色输出，采用接近 Mack-A 的分层配色：标题、菜单、提示、成功、警告和错误信息使用不同颜色。
- 支持通过标准 `NO_COLOR` 环境变量关闭颜色；非交互/重定向输出自动不着色。
- 管理主菜单、配置选择和修改菜单增加彩色显示。

### Fixed
- 修复颜色判断中误加反斜杠的问题；此前颜色环境变量判断始终不符合预期，导致 ANSI 颜色未能正常启用。
- 增加静态回归检查，覆盖五种默认端口、颜色开关及 routing 字段顺序。

### Validation
- GitHub Actions Bash 语法检查和项目静态检查需在本次提交后核实。
- 终端颜色显示受 SSH 客户端、终端类型和 NO_COLOR 环境变量影响；不同终端的具体配色效果需在 VPS 上确认。
- 端口默认值与配置生成由静态检查覆盖；仍需 VPS 实测安装、端口监听和客户端连通。

## [2.1.3-dev] - 2026-12-06 — Nginx 共享公网端口管理与配置输出规范化

### Added
- WS-Nginx（1/7）与 XHTTP-Nginx（7/7）首次安装任意一种时，可自定义共享公网 HTTPS 端口，默认 443。
- 将共享 Nginx 公网端口持久化到项目状态文件；后续安装另一种 Nginx 前置协议时自动沿用，不重复询问。
- 管理菜单增加修改共享 Nginx 公网监听端口的功能；更新时同步修改 Nginx 监听、HTTP 到 HTTPS 跳转和 WS/XHTTP 两种客户端链接。
- 端口变更成功后重新生成并输出已安装的 Nginx 前置协议链接；直连的其他五种协议不受影响。
- Nginx 配置列表显示 WS-Nginx / XHTTP-Nginx 实际公网连接端口，而非内部转发端口或 Unix Socket。

### Changed
- Nginx 前置的 WS 与 XHTTP 聚合在同一个公网 HTTPS server block 中，继续通过独立路径分流。
- HTTP 自动跳转使用状态文件记录的共享 HTTPS 端口；默认仍为 443。
- 统一端口输入界面，采用标题/说明与下一行 `端口 [默认值]:` 的交互形式；端口输入提示与安装日志输出分离，避免交错。
- Xray JSON 顶层字段输出顺序规范为 `log`、`dns`、`inbounds`、`outbounds`、`routing`、`policy`；仅规范可读性，不改变 JSON 对象语义。

### Validation
- 静态检查覆盖共享端口状态、Nginx listen、HTTP 跳转、客户端链接、管理修改入口和顶层 JSON 字段顺序。
- GitHub Actions Bash 语法与项目静态检查曾通过；共享端口迁移、Nginx reload 回滚和客户端实际连通仍需 VPS 实测。


## [2.1.2-dev] - 2026-12-06 — 修复 TLS 域名输入校验

### Fixed
- 修复交互输入函数默认值参数展开错误，避免提示中显示字面量 \${4-}，并确保将用户实际输入写入目标变量。
- TLS 域名输入自动去除首尾空白并统一转换为小写。
- 域名校验改为逐标签校验，拒绝空标签、标签首尾连字符、协议、端口和路径，同时接受正常的多级域名（例如 vrn.ithuayuan.top）。
- 补充静态回归检查，覆盖输入函数与域名标准化逻辑。

### Validation
- GitHub Actions Bash syntax and project static checks passed.
- 仍需在 VPS 上实际执行安装流程及 ACME HTTP-01 签发测试。

## [2.1.1-dev] - 2026-11-28 — 统一应用最终确认的 DNS、策略与路由配置

### Fixed
- DNS 统一设置为 `1.1.1.1`、`8.8.8.8`、`9.9.9.11`、`localhost`，启用 `UseIP` 并添加 `dns-out` 标签。
- DNS 查询路由规则置于规则列表首位，明确通过 `direct` 出站。
- Freedom 的 `domainStrategy: UseIP` 移至 `streamSettings.sockopt`，不再错误写入 `settings`。
- 保留 `handshake=4`、`bufferSize=10240`、广告黑洞 `response=http`、普通黑洞 `response=none`。
- 保留所有入站嗅探、广告域名、私有 IP 与 BitTorrent 规则；REALITY 私钥、UUID、Short ID 仍由安装流程动态生成，不写入仓库。

### Validation
- 更新静态检查以核对 DNS 标签、DNS 直连规则、DNS 服务器列表及 Freedom Sockopt 层级。
- GitHub Actions 静态检查需在提交后重新执行；真实 Xray 配置加载和客户端互通仍需 VPS 实测。

## [2.1.0-dev] - 2026-11-22 — 交互式管理面板与运维功能

### Added
- 新增持续运行的 13 项主菜单：安装、配置查看/修改/卸载、客户端链接/二维码、服务管理、日志、健康检查、证书续期检查、备份和恢复。
- 新增独立的 `lib/management.sh` 管理模块。
- 配置编辑支持 UUID、TCP 端口、WS/XHTTP 路径、REALITY dest/SNI 和 REALITY 密钥/Short ID 更新。
- 增加项目配置备份、SHA256 校验、恢复前快照、配置检查和失败回滚尝试。

### Fixed
- Xray 状态文件更新采用临时文件校验后原子替换。
- WS-Nginx、XHTTP-Nginx 的安装/卸载和路径编辑增加 Xray、状态文件、Nginx 聚合配置及 systemd drop-in 的跨组件回滚。
- 直连入站安装增加 Xray 配置与状态文件事务保护。
- 证书缺失且仍登记 Nginx 前置入站时，停止自动覆盖项目 Nginx 配置，避免破坏既有路由。

### Known limitations
- 暂不提供 TLS 域名迁移、证书私钥轮换、XHTTP-Nginx Socket 路径编辑。
- 备份恢复仅覆盖项目管理文件，不包括整个系统、防火墙/云安全组或 acme.sh 账户目录。
- GitHub Actions 静态检查不等于 VPS 故障注入、自动续期或客户端互通验收。

### Validation
- GitHub Actions Bash syntax and project static checks are required for this commit.
- Multi-inbound install/uninstall, Nginx route preservation, backup restoration and rollback still require isolated VPS fault-injection tests.

## [2.0.5-dev] - 2026-11-22 — Xray/Nginx 变更事务回滚增强

### Fixed
- Xray 配置变更现在先校验 JSON 与 Xray 配置，再重启并确认服务 active；配置测试、重启或运行状态检查失败时恢复原配置，并尝试恢复旧服务。
- Nginx 聚合配置测试或 reload 失败时，恢复之前的项目配置并尝试重新加载，避免把失败配置留在活动路径。

### Reference review
- 对照 mack-a、wulabing、zxcvos、hello-yunshu 与 233boy 的公开文档，整理后续菜单、链接/二维码、配置编辑、备份恢复和健康检查的优化方向。
- 本次不复制上游实现；继续保持七种入站独立管理、WS/XHTTP Nginx 共用 443 的项目架构。

### Validation
- 静态检查需在本次提交后由 GitHub Actions 重新执行。
- 回滚路径仍需在隔离测试 VPS 上注入故障验证；不能把静态检查视为真实服务恢复验收。

## [2.0.4-dev] - 2026-11-22 — 逐项安装进度、状态识别与统一链接汇总

### Added
- 菜单顶部显示七种入站的登记状态，区分已登记、未安装，以及状态文件与 Xray 配置不一致的异常情况。
- “安装全部七种”改为逐项顺序执行，每项显示序号、协议名称和配置标识；当前项完成基础验收后才进入下一项。
- 安装日志实时显示；每项安装后验证 Xray 配置、Xray 服务状态；Nginx 前置模式额外验证 Nginx 配置和服务状态。
- 安装成功后将客户端链接保存到状态文件；批量安装结束或中途失败时统一输出所有已保存链接和七种配置状态。
- 对此前版本已登记但尚未保存链接的入站，根据 UUID、端口、路径和 REALITY 参数重建客户端链接，避免已安装项目被跳过后没有链接可查看。
- 单项安装也使用相同的进度提示、验收和链接汇总。

### Validation
- 静态检查覆盖菜单状态、逐项流程、验收条件和统一链接汇总。
- GitHub Actions Bash 语法与静态检查仍需在提交后核实。
- 以上是安装流程基础验收，不等同于真实客户端互通测试。

## [2.0.3-dev] - 2026-11-22 — Xray 26.x 密钥标签与项目版本号修复

### Fixed
- 兼容 Xray 26.x 的真实输出标签 `Password (PublicKey):`，将其正确识别为 REALITY 客户端公钥。
- 项目版本号改用独立变量 `PROJECT_VERSION`，避免 source `/etc/os-release` 后被 Ubuntu 的系统 `VERSION` 覆盖，菜单不再误显示成 Ubuntu 版本号。
- 静态测试覆盖旧版、中间版及 Xray 26.x 三种 x25519 输出格式。

### Docs
- 补充 REALITY target 选择注意事项：不能仅凭 H2、TLS 1.3、X25519 三项判断，需检查目标 IP/ASN 和回落行为；Cloudflare CDN 不作为优先 target。

### Validation
- GitHub Actions Bash 语法与静态检查通过后再用于测试环境；仍需 VPS 实测密钥生成、Xray 配置加载与客户端连通。

## [2.0.2-dev] - 2026-11-22 — REALITY 密钥解析与输入提示修复

### Fixed
- `xray x25519` 解析同时兼容旧版 `Private key / Public key` 和新版 `PrivateKey / Password` 输出标签。
- REALITY dest 提示明确要求只填写主机名，不包含端口；目标端口单独输入，默认 443。
- 本机 REALITY 监听端口提示明确说明它是客户端连接 VPS 时使用的端口。
- 对 dest、目标端口和 SNI 增加输入校验；格式错误时给出针对性说明。
- README 增加完整输入示例，解释本机监听端口与 dest 目标端口的区别。

### Validation
- 静态检查增加两种 Xray 密钥输出格式的解析测试。
- GitHub Actions 验证 Bash 语法和项目静态检查；实际服务器端连接仍需 VPS 测试。

## [2.0.1-dev] - 2026-11-22 — Nginx 端口识别与分支安装修复

### Fixed
- 移除七合一脚本中遗留的 v1.0.0 菜单与 WS 安装函数，避免执行旧版 TCP/80 端口检查。
- 不再在依赖安装阶段无条件启动 Nginx；需要 ACME HTTP-01 时才检查并启动 Nginx。
- TCP/80 已由 Nginx 监听时允许继续；若由其他进程占用则显示监听信息并安全退出，不结束任何进程。
- TCP/443 检查区分 Nginx 与其他服务，避免误把 Nginx 自身视为冲突。
- README 安装命令改为显式下载 `feature/seven-inbound-modes`，防止从 `main` 获取旧版脚本。

### Validation
- GitHub Actions Bash 语法检查及项目静态检查通过。
- 尚未完成目标 VPS 的实际签发、Nginx 转发和客户端互通测试。

## [2.0.0-dev] - 2026-11-21 — 七种入站开发版

### Added
- 增加 TCP TLS Vision、TCP TLS、XHTTP REALITY、XHTTP TLS、XHTTP TLS + Nginx，形成七种 VLESS 入站模式。
- WS 与 XHTTP 的 Nginx 前置模式聚合到同一个 443 server block，以独立路径分流。
- 增加逐项安装、七项批量安装、查看和逐项卸载。
- XHTTP + Nginx 使用 Unix Socket 和受限 socket 权限；TLS 入站共用项目域名证书。

### Safety / limitations
- 1.x 到 2.x 暂不自动迁移；检测到旧版 tag 时停止，避免覆盖旧配置。
- 目前仅完成代码与静态检查设计，真实 VPS 安装、续期、socket 权限及客户端互通仍需实测。


本文件记录版本变化。每个正式版本发布时，应同步创建 GitHub Release，并将该版本条目作为 Release notes。

## [1.0.0] - 2026-11-18 — 初始开发版本

### Added
- 双协议首版：VLESS + WebSocket + TLS + Nginx，以及 VLESS + REALITY + Vision。
- REALITY 默认监听端口 8443，提供 dest、SNI、端口和密钥参数的基础管理。
- 补齐中文使用文档：准备工作、环境要求、安装/更新方式、导入链接规范、注意事项、修复说明、启动方式、相关目录、鸣谢和功能。
- 增加 geoip.dat / geosite.dat 的可选路径说明。

### Fixed
- Nginx 常驻 ACME HTTP-01 challenge webroot location。
- acme.sh 证书部署使用单一组合 reload hook。
- 续期 hook 处理证书属主/权限，并在重载前测试 Nginx 与 Xray 配置。
- 端口占用时只报告，不自动结束进程。

### Known limitations
- 当前是早期开发版本，尚未完成真实 VPS 安装、自动续期和客户端互通验收。
- 当前仅明确支持 Debian/Ubuntu。
- 独立的 Xray 前置 TLS/回落模式尚未实现。
- geoip.dat/geosite.dat 暂不由安装脚本自动下载或更新。
