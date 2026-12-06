# Nginx 静态伪装网站

本文记录 Xray-Dual-Protocol-OneKey 的静态网站资源、VPS 部署路径、Nginx 路由、安全边界和实测方法。该站点由 WS-Nginx（1/7）与 XHTTP-Nginx（7/7）共用，不属于代理协议本身，也不承担管理后台功能。

## 1. 目录布局

### 仓库源文件

| 仓库路径 | 用途 |
| --- | --- |
| `site/index.html` | FIELDNOTES 技术主题首页 |
| `site/styles.css` | 响应式页面样式 |
| `site/fluid.js` | 本地 WebGL 流体模拟 |
| `site/LICENSE` | 本项目网站资源许可 |
| `site/THIRD-PARTY-NOTICES` | 上游流体引擎的 MIT 版权与许可说明 |

### VPS 部署文件

| VPS 路径 | 用途 |
| --- | --- |
| `/var/www/xray-dual-site/` | 静态网站根目录 |
| `/var/www/xray-dual-site/index.html` | 首页 |
| `/var/www/xray-dual-site/styles.css` | 样式表 |
| `/var/www/xray-dual-site/fluid.js` | WebGL 流体引擎 |
| `/var/www/xray-dual-site/.xray-dual-site-managed` | 项目管理标记，非公开网页资源 |
| `/var/www/xray-acme/` | 独立 ACME HTTP-01 webroot |
| `/etc/nginx/conf.d/xray-dual.conf` | 项目生成的 Nginx 聚合配置 |
| `/etc/xray-dual-protocol/state.json` | 域名、共享 Nginx 端口和入站路径等状态 |

ACME webroot 与网站目录严格分离：HTTP-01 challenge 使用 `/var/www/xray-acme`，HTTPS 首页使用 `/var/www/xray-dual-site`。

## 2. Nginx 路由结构

WS 与 XHTTP 前置共用同一 HTTPS server block 和公网端口（默认 TCP/443，可使用项目管理功能调整），通过各自独立路径分流：

- TCP/80：`/.well-known/acme-challenge/` 从 ACME webroot 提供验证文件；其他请求跳转到对应 HTTPS 端口。
- HTTPS 首页 `/`：精确匹配，仅提供 `index.html`。
- `/styles.css`：精确匹配，仅提供本地 CSS。
- `/fluid.js`：精确匹配，仅提供本地 JavaScript。
- WS 路径：仅在 WS-Nginx 已安装时生成精确匹配的反向代理规则。
- XHTTP 路径：仅在 XHTTP-Nginx 已安装时生成到 `/run/xray-dual/xhttp.sock` 的 gRPC/Unix Socket 转发规则。
- 其他 HTTPS 路径：返回 404，不回退到首页。

安装、卸载或修改其中一种 Nginx 前置配置时，脚本按状态文件重新生成聚合配置，并保留另一种仍在使用的代理路径。卸载最后一个 Nginx 前置配置时，不自动删除网站文件，避免静默删除用户站点数据。

## 3. 安全与资源约束

- 不部署 PHP、数据库、WordPress/CMS、管理后台或用户提交表单。
- 页面资源由本机提供，不依赖第三方 CDN、远程字体、统计/分析服务或外部运行时脚本。
- 流体引擎基于 [PavelDoGreat/WebGL-Fluid-Simulation](https://github.com/PavelDoGreat/WebGL-Fluid-Simulation) 的 MIT 许可代码。项目移除了 Google Analytics、移动应用推广、外部社交/应用链接和 dat.GUI 控制面板，并保留上游许可。
- Nginx 配置 Content-Security-Policy：`default-src 'none'`、脚本/样式仅允许 `'self'`、图片允许本地和 data URI、`connect-src 'none'`，并禁止 object、外部 base、frame 和 form。
- 同时设置 `X-Content-Type-Options: nosniff`、`X-Frame-Options: DENY`、`Referrer-Policy: no-referrer` 和限制摄像头/麦克风/地理位置的 `Permissions-Policy`。
- CSS 与 JavaScript 设置七天缓存；HTML 首页不使用该静态资源缓存规则。
- WebGL 不可用时页面正文仍可显示；用户启用系统“减少动态效果”时不持续运行背景动画。实际渲染能力受浏览器、GPU 和驱动影响。

这些措施降低网站运行时依赖和攻击面，但不能替代系统安全更新、TLS 证书维护、SSH 加固、主机防火墙和云安全组管理。CSP 也不等同于对 JavaScript 源码的审计；源码检查和部署校验仍需持续维护。

## 4. 自动部署与覆盖保护

首次安装 WS-Nginx 或 XHTTP-Nginx 时，安装脚本会：

1. 从当前项目分支通过 HTTPS 获取 `index.html`、`styles.css` 和 `fluid.js`。
2. 对照脚本内固定的 Git blob SHA-1 值，检查文件是否与仓库预期版本一致。
3. 检查资源中常见的远程 URL、Fetch、XMLHttpRequest、WebSocket、EventSource 和 sendBeacon 特征。
4. 在 `/var/www` 下的临时目录中完成下载、校验与权限设置，再替换项目网站目录。
5. 设置 `root:root` 所有权，目录 755、文件 644；用管理标记识别项目目录。

SHA-1 在这里用于复核 Git blob 内容是否匹配脚本固定值，不应将其理解为独立的发布者身份认证机制。安装脚本下载来源仍是项目分支的 raw GitHub 文件。

若目标网站目录是非空目录且没有项目管理标记，脚本会拒绝覆盖；若目录或关键文件是符号链接，也会拒绝部署。已部署资源哈希完全匹配时会跳过重复下载。重新运行新版安装脚本时，若状态文件显示已有 WS-Nginx 或 XHTTP-Nginx，脚本会自动检查并补齐网站和首页路由，不要求卸载后重装代理。

项目备份/恢复包含 `/var/www/xray-dual-site`。这不包含 ACME 账户目录及整个 `/var/www` 下的其他网站。

## 5. VPS 验收方法

将域名替换为实际证书域名，在 VPS 本机执行：

```bash
DOMAIN=your-domain.example
PORT=443

curl -kI --resolve "$DOMAIN:$PORT:127.0.0.1" "https://$DOMAIN:$PORT/"
curl -kI --resolve "$DOMAIN:$PORT:127.0.0.1" "https://$DOMAIN:$PORT/styles.css"
curl -kI --resolve "$DOMAIN:$PORT:127.0.0.1" "https://$DOMAIN:$PORT/fluid.js"
curl -kI --resolve "$DOMAIN:$PORT:127.0.0.1" "https://$DOMAIN:$PORT/not-found"
```

预期状态与 MIME 类型：

| 路径 | 预期状态 | 预期 Content-Type |
| --- | ---: | --- |
| `/` | 200 | `text/html` |
| `/styles.css` | 200 | `text/css` |
| `/fluid.js` | 200 | `application/javascript` |
| 未知路径，例如 `/not-found` | 404 | Nginx 默认错误页类型 |

检查响应头中是否包含 CSP、X-Content-Type-Options、X-Frame-Options、Referrer-Policy 和 Permissions-Policy。由于示例使用 `-k`，该命令会跳过证书链验证；正式验证证书时应去掉 `-k`，并从外部客户端执行域名解析与 TLS 校验。

还需要分别确认 WS 与 XHTTP 客户端连接正常。HTTP 200/404 只能证明 Nginx 对这些 URL 的响应状态，不能代替代理客户端互通测试；`curl -I` 也只检查响应头，不会执行浏览器 JavaScript。

### 2026-12-06 实测记录

Debian 13 VPS 已完成以下实际检查：

- WS 与 XHTTP 两种代理均保持正常。
- `/`、`/styles.css` 和 `/fluid.js` 的 HTTPS HEAD 请求均返回 HTTP/2 200。
- 首页、CSS、JavaScript 的 MIME 类型正确，响应中包含预期安全响应头。
- `/not-found` 返回 HTTP/2 404，没有将未知 URL 回退到首页。

本次记录确认的是 VPS 的 HTTP 路由和代理兼容性。不同浏览器/GPU 的 WebGL 实际渲染、鼠标/触屏交互、减少动态效果行为仍应在浏览器中单独检查，不能由 curl 或 GitHub Actions 静态检查代替。
