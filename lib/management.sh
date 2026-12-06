#!/usr/bin/env bash
# Management panel; sourced by install.sh after core functions.
set -o pipefail
MGR_BACKUPS=/var/backups/xray-dual-protocol
MGR_TAGS=(ws-nginx tcp-reality-vision tcp-tls-vision tcp-tls xhttp-reality xhttp-tls xhttp-nginx)
MGR_NAMES=("WS + TLS + Nginx" "TCP + REALITY + Vision" "TCP + TLS + Vision" "TCP + TLS" "XHTTP + REALITY" "XHTTP + TLS" "XHTTP + TLS + Nginx")
mgr_status(){
 local n=0 t
 for t in "${MGR_TAGS[@]}"; do has "$t" && ((n+=1)); done
 ui_title "========== 服务状态 =========="
 systemctl is-active --quiet xray && ui_ok "Xray 服务运行正常" || ui_error "Xray 服务未运行/异常"
 if has ws-nginx || has xhttp-nginx; then
   systemctl is-active --quiet nginx && ui_ok "Nginx 服务运行正常" || ui_error "Nginx 服务未运行/异常"
 else
   systemctl is-active --quiet nginx && ui_info "Nginx 已运行（当前配置不依赖它）" || ui_info "Nginx 未运行（当前配置不依赖它）"
 fi
 if [[ -s "$CERT" ]] && openssl x509 -in "$CERT" -noout -checkend 0 >/dev/null 2>&1; then ui_ok "TLS 证书有效"; else ui_warn "TLS 证书未安装或无效"; fi
 ui_info "已安装配置：$n / 7"
 ui_title "=============================="
}
mgr_select(){
 local i
 for i in "${!MGR_TAGS[@]}"; do
   if has "${MGR_TAGS[$i]}"; then ui_menu "$(printf '%d. %s [已安装]' "$((i+1))" "${MGR_NAMES[$i]}")"
   else ui_menu "$(printf '%d. %s [未安装]' "$((i+1))" "${MGR_NAMES[$i]}")"; fi
 done
 ui_prompt "请输入配置编号（1-7）；输入 0 返回： "
 read -r MGR_CHOICE
 [[ "$MGR_CHOICE" == 0 ]] && return 1
 [[ "$MGR_CHOICE" =~ ^[1-7]$ ]] || { echo "编号无效"; return 1; }
 MGR_INDEX=$((MGR_CHOICE-1)); MGR_TAG="${MGR_TAGS[$MGR_INDEX]}"; MGR_NAME="${MGR_NAMES[$MGR_INDEX]}"
}
mgr_install(){
 mgr_select || return 0
 case "$MGR_TAG" in
 ws-nginx) install_one "$MGR_NAME" "$MGR_TAG" add_ws2;;
 tcp-reality-vision) install_one "$MGR_NAME" "$MGR_TAG" add_direct2_reality;;
 tcp-tls-vision) install_one "$MGR_NAME" "$MGR_TAG" add_direct2_tlsvision;;
 tcp-tls) install_one "$MGR_NAME" "$MGR_TAG" add_direct2_tls;;
 xhttp-reality) install_one "$MGR_NAME" "$MGR_TAG" add_direct2_xreality;;
 xhttp-tls) install_one "$MGR_NAME" "$MGR_TAG" add_direct2_xtls;;
 xhttp-nginx) install_one "$MGR_NAME" "$MGR_TAG" add_xhttp_nginx2;;
 esac
}
mgr_list(){
 local i t p net st
 printf '%-4s %-28s %-13s %-9s %-8s\n' 编号 配置 状态 连接端口 传输
 for i in "${!MGR_TAGS[@]}"; do
  t="${MGR_TAGS[$i]}"
  if ! has "$t"; then st=未安装; p=-; net=-
  elif ! jq -e --arg t "$t" '.inbounds[]?|select(.tag==$t)' "$CONF" >/dev/null; then st=状态不一致; p=-; net=-
  else
   if inbound_health "$t"; then st=服务正常; else st=服务异常; fi
   if [[ "$t" == ws-nginx || "$t" == xhttp-nginx ]]; then
     p=$(jq -r '.nginx_port // 443' "$STATE_FILE")
   else
     p=$(jq -r --arg t "$t" '.inbounds[]?|select(.tag==$t)|(.port//"unix")' "$CONF"|head -n1)
   fi
   net=$(jq -r --arg t "$t" '.inbounds[]?|select(.tag==$t)|(.streamSettings.network//"-")' "$CONF"|head -n1)
  fi
  printf '%-4s %-28s %-13s %-9s %-8s\n' "$((i+1))" "${MGR_NAMES[$i]}" "$st" "$p" "$net"
 done
}
mgr_links(){
 local t
 for t in "${MGR_TAGS[@]}"; do
   has "$t" || continue
   if ! jq -e --arg t "$t" '.inbounds[]?|select(.tag==$t)' "$CONF" >/dev/null 2>&1; then echo "[$t] 状态异常：Xray 入站缺失"; continue; fi
   printf '[%s]\n' "$(protocol_full_name "$t")"
    make_saved_link "$t" || echo "链接生成失败"
 done
}
mgr_qr(){
 command -v qrencode >/dev/null || { echo "请安装 qrencode"; return 1; }
 local t l
 for t in "${MGR_TAGS[@]}"; do
   has "$t" || continue
   jq -e --arg t "$t" '.inbounds[]?|select(.tag==$t)' "$CONF" >/dev/null 2>&1 || { echo "[$t] 状态异常，跳过"; continue; }
   l=$(make_saved_link "$t") || { echo "[$t] 链接生成失败"; continue; }
   printf '[%s]\n' "$(protocol_full_name "$t")"
    qrencode -t ANSIUTF8 -m 1 "$l"
 done
}
mgr_services(){
 local s a u v; local -a units=()
 echo "1 Xray  2 Nginx  3 两者"; read -rp "选择服务（0 返回）: " s
 [[ "$s" == 0 ]] && return
 case "$s" in 1) units=(xray);; 2) units=(nginx);; 3) units=(xray nginx);; *) echo 无效; return 1;; esac
 echo "1 启动  2 停止  3 重启"; read -rp "操作: " a
 case "$a" in 1) v=start;; 2) v=stop;; 3) v=restart;; *) echo 无效; return 1;; esac
 if [[ "$v" == stop && " ${units[*]} " == *" nginx "* ]] && { has ws-nginx || has xhttp-nginx; }; then read -rp "停止 Nginx 会中断前置入站，确认？[y/N] " a; [[ "$a" == [yY] ]] || return; fi
 for u in "${units[@]}"; do systemctl "$v" "$u" || echo "$u 操作失败"; done
}
mgr_logs(){
 local s n u; echo "1 Xray  2 Nginx"; read -rp "选择日志（0 返回）: " s
 case "$s" in 1) u=xray;; 2) u=nginx;; 0) return;; *) echo 无效; return 1;; esac
 read -rp "最近行数 [100]: " n; n="${n:-100}"
 [[ "$n" =~ ^[1-9][0-9]{0,4}$ ]] || { echo 行数无效; return 1; }
 journalctl -u "$u" -n "$n" --no-pager
}
mgr_health(){
 local bad=0 t p domain
 echo "========== 配置健康检查 =========="
 if jq -e '.inbounds|type=="object"' "$STATE_FILE" >/dev/null 2>&1; then echo "[通过] 项目状态 JSON"; else echo "[失败] 项目状态 JSON"; ((bad+=1)); fi
 if xray_test >/dev/null 2>&1; then echo "[通过] Xray 配置语法及服务账户读取权限"; else echo "[失败] Xray 配置语法"; ((bad+=1)); fi
 if systemctl is-active --quiet xray; then echo "[通过] Xray 服务运行"; else echo "[失败] Xray 服务未运行"; ((bad+=1)); fi
 if nginx -t >/dev/null 2>&1; then echo "[通过] Nginx 配置语法"; else echo "[失败] Nginx 配置语法"; ((bad+=1)); fi
 if has ws-nginx || has xhttp-nginx; then
   if systemctl is-active --quiet nginx; then echo "[通过] Nginx 前置服务运行"; else echo "[失败] Nginx 前置服务未运行"; ((bad+=1)); fi
 fi
 domain=$(jq -r '.domain // ""' "$STATE_FILE")
 if [[ -n "$domain" && ( -s "$CERT" ) ]]; then
   if openssl x509 -in "$CERT" -noout -checkhost "$domain" >/dev/null 2>&1 && openssl x509 -in "$CERT" -noout -checkend 0 >/dev/null 2>&1; then echo "[通过] TLS 证书匹配域名且未过期"; else echo "[失败] TLS 证书不匹配或已过期"; ((bad+=1)); fi
 elif [[ -n "$domain" ]]; then echo "[失败] 状态中记录域名但证书缺失"; ((bad+=1)); fi
 for t in "${MGR_TAGS[@]}"; do
   if has "$t"; then
     if jq -e --arg t "$t" '.inbounds[]?|select(.tag==$t)' "$CONF" >/dev/null 2>&1; then echo "[通过] $t 入站存在"; else echo "[失败] $t 状态记录与 Xray 入站不一致"; ((bad+=1)); fi
   fi
 done
 if has ws-nginx; then
   p=$(jq -r '.inbounds["ws-nginx"].path // ""' "$STATE_FILE")
   if [[ -n "$p" ]] && grep -Fq "location = $p" "$NGINX"; then echo "[通过] WS Nginx 路由"; else echo "[失败] WS Nginx 路由缺失"; ((bad+=1)); fi
 fi
 if has xhttp-nginx; then
   p=$(jq -r '.inbounds["xhttp-nginx"].path // ""' "$STATE_FILE")
   if [[ -n "$p" ]] && grep -Fq "location ^~ $p" "$NGINX"; then echo "[通过] XHTTP Nginx 路由"; else echo "[失败] XHTTP Nginx 路由缺失"; ((bad+=1)); fi
   if [[ -S "$SOCKET" ]]; then echo "[通过] XHTTP Unix Socket 存在"; else echo "[失败] XHTTP Unix Socket 不存在"; ((bad+=1)); fi
 fi
 if has ws-nginx || has xhttp-nginx; then
   if [[ -f "$SITE_ROOT/.xray-dual-site-managed" && -s "$SITE_ROOT/index.html" && -s "$SITE_ROOT/styles.css" && -s "$SITE_ROOT/fluid.js" ]]; then
     if [[ "$(stat -c '%U:%G:%a' "$SITE_ROOT" 2>/dev/null)" == "root:root:755" && "$(stat -c '%U:%G:%a' "$SITE_ROOT/index.html" 2>/dev/null)" == "root:root:644" ]]; then
       echo "[通过] 静态伪装网站文件及只读权限"
     else echo "[失败] 静态网站目录/首页权限不符合 root:root 755/644"; ((bad+=1)); fi
   else echo "[失败] 静态伪装网站文件缺失或未部署"; ((bad+=1)); fi
 fi
 echo "健康检查结束，问题数：$bad"
 echo "注意：该检查是本机配置/服务检查，不代表公网链路或客户端握手成功"
 echo "=================================="
 return "$((bad>0))"
}
mgr_cert(){
 local ac="$HOME/.acme.sh/acme.sh" ans cron_entry
 ui_title "========== TLS 证书与自动续期检查 =========="
 if [[ -s "$CERT" ]]; then
   openssl x509 -in "$CERT" -noout -subject -issuer -dates
   if openssl x509 -in "$CERT" -noout -checkend 2592000 >/dev/null 2>&1; then ui_ok "证书当前有效，且剩余时间超过 30 天"
   elif openssl x509 -in "$CERT" -noout -checkend 0 >/dev/null 2>&1; then ui_warn "证书仍有效，但将在 30 天内到期"
   else ui_error "证书已过期或无法读取"; fi
 else ui_error "证书文件不存在"; fi
 if [[ -x "$ac" ]]; then
   ui_title "---- acme.sh 证书登记 ----"
   "$ac" --list || ui_warn "读取 acme.sh 证书列表失败"
   cron_entry=$(crontab -l 2>/dev/null | grep -F 'acme.sh' || true)
   if [[ -n "$cron_entry" ]]; then ui_ok "检测到 acme.sh 定时任务"; else ui_error "未在当前 root 用户 crontab 中发现 acme.sh 定时任务"; fi
   if systemctl is-active --quiet cron; then ui_ok "cron 服务正在运行"; else ui_error "cron 服务未运行"; fi
   if [[ -x "$HOOK" ]]; then ui_ok "证书更新 Hook 存在且可执行"; else ui_error "证书更新 Hook 缺失或不可执行"; fi
   ui_warn "以上检查只能确认定时任务和 Hook 的配置状态，不能证明 CA 已成功完成过自动续期。"
   read -rp "现在执行一次 acme.sh 到期检查？[y/N] " ans
   if [[ "$ans" == [yY] ]]; then
     if "$ac" --cron --home "$HOME/.acme.sh"; then ui_ok "acme.sh 检查命令执行完成；请结合日志确认是否发生续期及 Hook 执行结果"
     else ui_error "acme.sh 检查失败，请查看输出和日志"; fi
   fi
 else ui_error "未找到 root 用户目录下的 acme.sh"; fi
 ui_title "============================================"
}
mgr_backup(){
 local f stamp p manifest_tmp
 mkdir -p "$MGR_BACKUPS"; chmod 700 "$MGR_BACKUPS"
 [[ -s "$CONF" && -s "$STATE_FILE" ]] || { echo "配置文件缺失"; return 1; }
 stamp=$(date +%Y%m%d-%H%M%S); f="$MGR_BACKUPS/xray-dual-$stamp.tar.gz"
 local -a paths=(var/www/xray-dual-site usr/local/bin/xray usr/local/share/xray/geoip.dat usr/local/share/xray/geosite.dat etc/systemd/system/xray.service etc/systemd/system/xray@.service etc/systemd/system/xray.service.d etc/systemd/system/xray@.service.d etc/logrotate.d/xray usr/local/etc/xray/config.json etc/xray-dual-protocol/state.json etc/nginx/conf.d/xray-dual.conf ssl/xray.crt ssl/xray.key usr/local/sbin/xray-dual-cert-reload); local -a keep=()
 for p in "${paths[@]}"; do [[ -e "/$p" ]] && keep+=("$p"); done
 manifest_tmp=$(mktemp)
 { echo "format=2"; if [[ -x /usr/local/bin/xray ]]; then echo "core_installed=yes"; else echo "core_installed=no"; fi; } >"$manifest_tmp"
 tar -C / -czf "$f" "${keep[@]}" --transform="s|^$(basename "$manifest_tmp")$|xray-dual-protocol-backup-manifest.txt|" -C "$(dirname "$manifest_tmp")" "$(basename "$manifest_tmp")" || { rm -f "$f" "$manifest_tmp"; return 1; }
 rm -f "$manifest_tmp"
 chmod 600 "$f"; sha256sum "$f" >"$f.sha256"; chmod 600 "$f.sha256"
 echo "备份完成：$f"
 echo "包含：Xray 配置/状态、静态伪装网站（如已部署）、核心程序与 Geo 数据（如已安装）、systemd 单元、Nginx 配置、TLS 证书及续期 Hook。"
 echo "备份包含 UUID、REALITY 私钥和 TLS 私钥，请妥善保管"
}
mgr_restore_core_test(){ [[ ! -x /usr/local/bin/xray ]] || xray_test >/dev/null 2>&1; }
mgr_restore_files(){
 local d="$1" p manifest="$1/xray-dual-protocol-backup-manifest.txt"
 [[ -s "$d/usr/local/etc/xray/config.json" && -s "$d/etc/xray-dual-protocol/state.json" ]] || return 1
 install -D -m 600 "$d/usr/local/etc/xray/config.json" "$CONF"; secure_xray_config || return 1; install -D -m 600 "$d/etc/xray-dual-protocol/state.json" "$STATE_FILE"
 if [[ -d "$d/var/www/xray-dual-site" ]]; then rm -rf /var/www/xray-dual-site; cp -a "$d/var/www/xray-dual-site" /var/www/; fi
 for p in etc/nginx/conf.d/xray-dual.conf ssl/xray.crt ssl/xray.key etc/systemd/system/xray.service.d/dual-protocol.conf usr/local/sbin/xray-dual-cert-reload; do if [[ -f "$d/$p" ]]; then case "$p" in ssl/xray.key) install -D -m 600 "$d/$p" "/$p";; usr/local/sbin/xray-dual-cert-reload) install -D -m 755 "$d/$p" "/$p";; *) install -D -m 644 "$d/$p" "/$p";; esac; else rm -f "/$p"; fi; done
 if [[ -f "$manifest" ]]; then
   rm -rf /etc/systemd/system/xray.service.d /etc/systemd/system/xray@.service.d
   [[ -d "$d/etc/systemd/system/xray.service.d" ]] && cp -a "$d/etc/systemd/system/xray.service.d" /etc/systemd/system/
   [[ -d "$d/etc/systemd/system/xray@.service.d" ]] && cp -a "$d/etc/systemd/system/xray@.service.d" /etc/systemd/system/
 else
   [[ -d "$d/etc/systemd/system/xray.service.d" ]] && { rm -rf /etc/systemd/system/xray.service.d; cp -a "$d/etc/systemd/system/xray.service.d" /etc/systemd/system/; }
   [[ -d "$d/etc/systemd/system/xray@.service.d" ]] && { rm -rf /etc/systemd/system/xray@.service.d; cp -a "$d/etc/systemd/system/xray@.service.d" /etc/systemd/system/; }
 fi
 if [[ -f "$d/etc/logrotate.d/xray" ]]; then install -D -m 644 "$d/etc/logrotate.d/xray" /etc/logrotate.d/xray; else rm -f /etc/logrotate.d/xray; fi
 if [[ -f "$manifest" ]]; then for p in usr/local/bin/xray usr/local/share/xray/geoip.dat usr/local/share/xray/geosite.dat etc/systemd/system/xray.service etc/systemd/system/xray@.service; do if [[ -f "$d/$p" ]]; then case "$p" in usr/local/bin/xray) install -D -m 755 "$d/$p" "/$p";; etc/systemd/system/*) install -D -m 644 "$d/$p" "/$p";; *) install -D -m 644 "$d/$p" "/$p";; esac; else rm -f "/$p"; fi; done; fi
}
mgr_restore(){
 local -a files=(); local f n=0 choice selected tmp old p
 mkdir -p "$MGR_BACKUPS"
 while IFS= read -r f; do files+=("$f"); done < <(find "$MGR_BACKUPS" -maxdepth 1 -type f -name 'xray-dual-*.tar.gz'|sort -r)
 ((${#files[@]})) || { echo "没有备份"; return 1; }
 for f in "${files[@]}"; do ((n+=1)); echo "$n. $(basename "$f")"; done
 read -rp "选择备份（0 返回）: " choice; [[ "$choice" == 0 ]] && return
 [[ "$choice" =~ ^[0-9]+$ ]] && ((choice>0 && choice<=${#files[@]})) || { echo "编号无效"; return 1; }
 selected="${files[$((choice-1))]}"
 read -rp "恢复将覆盖当前项目配置，是否继续？[y/N] " confirm
 [[ "$confirm" == [yY] ]] || return 0
 echo "[安全] 先自动备份当前配置，再执行恢复"
 mgr_backup || { echo "恢复前自动备份失败，取消恢复"; return 1; }
 (cd "$MGR_BACKUPS" && sha256sum -c "$(basename "$selected").sha256") || return 1
 while IFS= read -r p; do case "$p" in usr/local/bin/xray|usr/local/share/xray/geoip.dat|usr/local/share/xray/geosite.dat|etc/systemd/system/xray.service|etc/systemd/system/xray@.service|etc/systemd/system/xray.service.d/|etc/systemd/system/xray.service.d/*|etc/systemd/system/xray@.service.d/|etc/systemd/system/xray@.service.d/*|etc/logrotate.d/xray|usr/local/etc/xray/config.json|etc/xray-dual-protocol/state.json|etc/nginx/conf.d/xray-dual.conf|ssl/xray.crt|ssl/xray.key|etc/systemd/system/xray.service.d/dual-protocol.conf|usr/local/sbin/xray-dual-cert-reload|var/www/xray-dual-site/|var/www/xray-dual-site/*|xray-dual-protocol-backup-manifest.txt) ;; *) echo "备份含非预期路径 $p"; return 1;; esac; done < <(tar -tzf "$selected") || return 1
 tmp=$(mktemp -d); old=$(mktemp -d); tar -xzf "$selected" -C "$tmp" || { rm -rf "$tmp" "$old"; return 1; }
 for p in var/www/xray-dual-site usr/local/bin/xray usr/local/share/xray/geoip.dat usr/local/share/xray/geosite.dat etc/systemd/system/xray.service etc/systemd/system/xray@.service etc/logrotate.d/xray usr/local/etc/xray/config.json etc/xray-dual-protocol/state.json etc/nginx/conf.d/xray-dual.conf ssl/xray.crt ssl/xray.key usr/local/sbin/xray-dual-cert-reload; do if [[ -e "/$p" ]]; then mkdir -p "$old/$(dirname "$p")"; cp -a "/$p" "$old/$p"; fi; done
   for p in etc/systemd/system/xray.service.d etc/systemd/system/xray@.service.d; do if [[ -d "/$p" ]]; then mkdir -p "$old/$(dirname "$p")"; cp -a "/$p" "$old/$p"; fi; done
   { echo "format=2"; if [[ -x /usr/local/bin/xray ]]; then echo "core_installed=yes"; else echo "core_installed=no"; fi; } >"$old/xray-dual-protocol-backup-manifest.txt"
 if ! mgr_restore_files "$tmp" || ! jq -e '.inbounds|type=="object"' "$STATE_FILE" >/dev/null || ! mgr_restore_core_test || ! nginx -t >/dev/null 2>&1; then mgr_restore_files "$old" || true; rm -rf "$tmp" "$old"; echo "恢复校验失败，已尝试回滚"; return 1; fi
 systemctl daemon-reload
 if { [[ -x /usr/local/bin/xray ]] && { ! systemctl restart xray || ! systemctl is-active --quiet xray; }; } || { systemctl is-active --quiet nginx && ! systemctl reload nginx; }; then mgr_restore_files "$old" || true; systemctl daemon-reload; if [[ -x /usr/local/bin/xray ]]; then xray_test >/dev/null 2>&1 && systemctl restart xray >/dev/null 2>&1 || true; fi; nginx -t >/dev/null 2>&1 && systemctl reload nginx >/dev/null 2>&1 || true; rm -rf "$tmp" "$old"; echo "服务恢复失败，已尝试回滚"; return 1; fi
 rm -rf "$tmp" "$old"; echo "备份恢复完成"
}
mgr_xray_version(){
 if [[ -x /usr/local/bin/xray ]]; then /usr/local/bin/xray version 2>/dev/null | head -n 1; else echo "未安装"; fi
}
mgr_core_snapshot(){
 local d="$1" p; mkdir -p "$d"
 for p in usr/local/bin/xray usr/local/share/xray/geoip.dat usr/local/share/xray/geosite.dat; do [[ -f "/$p" ]] && install -D -m 755 "/$p" "$d/$p" || :; done
}
mgr_core_rollback(){
 local d="$1" p
 for p in usr/local/bin/xray usr/local/share/xray/geoip.dat usr/local/share/xray/geosite.dat; do if [[ -f "$d/$p" ]]; then install -D -m 755 "$d/$p" "/$p"; else rm -f "/$p"; fi; done
 systemctl daemon-reload
 xray_test >/dev/null 2>&1 && systemctl restart xray >/dev/null 2>&1 && systemctl is-active --quiet xray
}
mgr_update_core(){
 local installer snapshot before after answer
 [[ -x /usr/local/bin/xray ]] || { ui_error "未检测到 /usr/local/bin/xray，无法执行原地更新"; return 1; }
 [[ -s "$CONF" ]] || { ui_error "Xray 配置不存在，拒绝更新"; return 1; }
 before=$(mgr_xray_version); ui_title "========== 更新 Xray-core =========="; ui_info "当前版本：$before"
 ui_warn "仅更新官方稳定版核心及随包 Geo 数据；保留现有配置、七种入站、状态文件和 systemd 服务定义。"
 ui_warn "如果 SSH 本身经由此 Xray 节点连接，更新重启可能中断当前会话，请先准备备用连接。"
 installer=$(mktemp); snapshot=$(mktemp -d)
 if ! curl -fsSL --retry 3 https://github.com/XTLS/Xray-install/raw/main/install-release.sh -o "$installer"; then rm -f "$installer"; rm -rf "$snapshot"; ui_error "下载官方 Xray 安装脚本失败"; return 1; fi
 chmod 700 "$installer"; ui_info "正在查询官方最新稳定版..."
 if ! bash "$installer" check; then rm -f "$installer"; rm -rf "$snapshot"; ui_error "查询更新失败，请检查 VPS 到 GitHub 的网络连接"; return 1; fi
 read -rp "确认备份并更新到最新稳定版？[y/N] " answer
 [[ "$answer" == [yY] ]] || { rm -f "$installer"; rm -rf "$snapshot"; ui_info "已取消更新"; return 0; }
 mgr_backup || { rm -f "$installer"; rm -rf "$snapshot"; ui_error "更新前项目备份失败，取消更新"; return 1; }
 mgr_core_snapshot "$snapshot"; ui_info "开始更新 Xray-core..."
 if bash "$installer" install --no-update-service && command -v xray >/dev/null 2>&1 && xray_test >/dev/null 2>&1 && systemctl restart xray && systemctl is-active --quiet xray; then
   after=$(mgr_xray_version); rm -f "$installer"; rm -rf "$snapshot"; ui_ok "Xray-core 更新成功"; ui_info "更新前：$before"; ui_info "更新后：$after"; return 0
 fi
 ui_error "更新后配置测试或服务运行检查失败，正在恢复旧核心..."
 if mgr_core_rollback "$snapshot"; then ui_ok "旧核心已恢复，Xray 服务已重新运行"; else ui_error "自动恢复未能确认服务正常，请立即检查 systemctl status xray 和 journalctl -u xray"; fi
 rm -f "$installer"; rm -rf "$snapshot"; return 1
}
mgr_uninstall_core(){
 local installer dropin_tmp confirm p
 [[ -x /usr/local/bin/xray ]] || { ui_warn "未检测到 Xray-core 可执行文件"; return 1; }
 ui_title "========== 卸载 Xray-core =========="
 ui_warn "此操作会停止并移除 Xray 核心程序及其 systemd 服务单元，七种节点将全部停止。"
 ui_info "保留项目配置、七种入站登记、UUID、REALITY 密钥、客户端链接、Nginx 配置、TLS 证书、续期 Hook 和项目管理脚本。"
 ui_info "卸载前会创建完整项目备份；不会使用官方安装器的 --purge 参数。"
 read -rp "如确认卸载，请输入 UNINSTALL XRAY： " confirm
 [[ "$confirm" == "UNINSTALL XRAY" ]] || { ui_info "确认内容不匹配，已取消"; return 0; }
 mgr_backup || { ui_error "卸载前备份失败，取消卸载"; return 1; }
 installer=$(mktemp); dropin_tmp=$(mktemp -d)
 if ! curl -fsSL --retry 3 https://github.com/XTLS/Xray-install/raw/main/install-release.sh -o "$installer"; then rm -f "$installer"; rm -rf "$dropin_tmp"; ui_error "下载官方卸载脚本失败"; return 1; fi
 chmod 700 "$installer"
 for p in usr/local/bin/xray usr/local/share/xray etc/systemd/system/xray.service etc/systemd/system/xray@.service etc/systemd/system/xray.service.d etc/systemd/system/xray@.service.d; do if [[ -e "/$p" ]]; then mkdir -p "$dropin_tmp/$(dirname "$p")"; cp -a "/$p" "$dropin_tmp/$p"; fi; done
 if [[ -f /etc/logrotate.d/xray ]]; then cp -a /etc/logrotate.d/xray "$dropin_tmp/logrotate-xray"; fi
 systemctl stop xray >/dev/null 2>&1 || true
 if ! bash "$installer" remove; then
   for p in usr/local/bin/xray usr/local/share/xray etc/systemd/system/xray.service etc/systemd/system/xray@.service; do if [[ -e "$dropin_tmp/$p" ]]; then mkdir -p "/$(dirname "$p")"; cp -a "$dropin_tmp/$p" "/$p"; fi; done
   for p in etc/systemd/system/xray.service.d etc/systemd/system/xray@.service.d; do if [[ -d "$dropin_tmp/$p" ]]; then mkdir -p /etc/systemd/system; cp -a "$dropin_tmp/$p" /etc/systemd/system/; fi; done
   [[ -f "$dropin_tmp/logrotate-xray" ]] && install -D -m 644 "$dropin_tmp/logrotate-xray" /etc/logrotate.d/xray
   systemctl daemon-reload; xray_test >/dev/null 2>&1 && systemctl restart xray >/dev/null 2>&1 || true
   rm -f "$installer"; rm -rf "$dropin_tmp"; ui_error "官方卸载程序返回失败；已尝试恢复核心文件和服务，请检查 Xray 状态"; return 1
 fi
 for p in etc/systemd/system/xray.service.d etc/systemd/system/xray@.service.d; do if [[ -d "$dropin_tmp/$p" ]]; then cp -a "$dropin_tmp/$p" /etc/systemd/system/; fi; done
 [[ -f "$dropin_tmp/logrotate-xray" ]] && install -D -m 644 "$dropin_tmp/logrotate-xray" /etc/logrotate.d/xray
 systemctl daemon-reload; rm -f "$installer"; rm -rf "$dropin_tmp"
 if [[ ! -e /usr/local/bin/xray ]] && ! systemctl list-unit-files | grep -q "^xray\.service"; then ui_ok "Xray-core 已卸载"; ui_info "项目配置、状态、证书和 Nginx 文件已保留；重新安装核心后可继续使用。"; return 0; fi
 ui_error "卸载后仍检测到 Xray 程序或服务单元，请检查卸载结果"; return 1
}
mgr_modify(){
 mgr_select || return
 has "$MGR_TAG" || { echo "配置未安装"; return 1; }
 jq -e --arg t "$MGR_TAG" '.inbounds[]?|select(.tag==$t)' "$CONF" >/dev/null || { echo "状态与 Xray 入站不一致，拒绝修改"; return 1; }
 ui_section "修改 $MGR_NAME"
 ui_menu "1. 重新生成 UUID"
 [[ "$MGR_TAG" == xhttp-nginx ]] || ui_menu "2. 修改监听端口（WS-Nginx 为本机内部端口）"
 case "$MGR_TAG" in ws-nginx|xhttp-reality|xhttp-tls|xhttp-nginx) ui_menu "3. 修改传输路径";; esac
 case "$MGR_TAG" in tcp-reality-vision|xhttp-reality) ui_menu "4. 修改 REALITY dest / SNI"; ui_menu "5. 重新生成 REALITY 密钥和 Short ID";; esac
 case "$MGR_TAG" in ws-nginx|xhttp-nginx) ui_menu "6. 修改共享 Nginx 公网监听端口（WS / XHTTP 前置共用）";; esac
 ui_prompt "选择（0 返回）: "
 read -r choice
 [[ "$choice" == 0 ]] && return
 local tmp st value tag="$MGR_TAG" oldport dest dp sni sid
 tmp=$(mktemp); st=$(mktemp)
 case "$choice" in
  1)
   value=$(new_uuid)
   jq --arg t "$tag" --arg id "$value" '.inbounds|=map(if .tag==$t then .settings.clients[0].id=$id else . end)' "$CONF" >"$tmp"
   jq --arg t "$tag" --arg id "$value" '.inbounds[$t].uuid=$id|.inbounds[$t].link=""' "$STATE_FILE" >"$st"
   ;;
  2)
   [[ "$tag" != xhttp-nginx ]] || { rm -f "$tmp" "$st"; echo "XHTTP-Nginx 使用 Unix Socket，没有 TCP 监听端口"; return 1; }
   oldport=$(jq -r --arg t "$tag" '.inbounds[$t].port // empty' "$STATE_FILE")
   read -rp "新的监听端口: " value
   valid_port "$value" || { rm -f "$tmp" "$st"; echo "端口无效"; return 1; }
   if [[ "$value" != "$oldport" ]] && ss -H -lnt "( sport = :$value )" 2>/dev/null | grep -q .; then rm -f "$tmp" "$st"; echo "端口已占用"; return 1; fi
   jq --arg t "$tag" --argjson p "$value" '.inbounds|=map(if .tag==$t then .port=$p else . end)' "$CONF" >"$tmp"
   jq --arg t "$tag" --argjson p "$value" '.inbounds[$t].port=$p|.inbounds[$t].link=""' "$STATE_FILE" >"$st"
   ;;
  3)
   case "$tag" in ws-nginx|xhttp-reality|xhttp-tls|xhttp-nginx);; *) rm -f "$tmp" "$st"; echo "此传输模式没有可编辑的路径"; return 1;; esac
   read -rp "新的路径（必须以 / 开头）: " value
   [[ "$value" == /* && "$value" != *" "* && "$value" != *"?"* && "$value" != *"#"* ]] || { rm -f "$tmp" "$st"; echo "路径格式无效"; return 1; }
   if jq -e --arg t "$tag" --arg p "$value" '[.inbounds|to_entries[]|select(.key!=$t and .value.path==$p)]|length>0' "$STATE_FILE" >/dev/null; then
     rm -f "$tmp" "$st"; echo "该路径已被其他入站使用，请选择不同路径"; return 1
   fi
   if [[ "$tag" == ws-nginx ]]; then
     jq --arg t "$tag" --arg p "$value" '.inbounds|=map(if .tag==$t then .streamSettings.wsSettings.path=$p else . end)' "$CONF" >"$tmp"
   else
     jq --arg t "$tag" --arg p "$value" '.inbounds|=map(if .tag==$t then .streamSettings.xhttpSettings.path=$p else . end)' "$CONF" >"$tmp"
   fi
   jq --arg t "$tag" --arg p "$value" '.inbounds[$t].path=$p|.inbounds[$t].link=""' "$STATE_FILE" >"$st"
   ;;
  4)
   [[ "$tag" == tcp-reality-vision || "$tag" == xhttp-reality ]] || { rm -f "$tmp" "$st"; echo "此配置不是 REALITY"; return 1; }
   ui_title "========== 修改 REALITY 伪装参数 =========="
   ui_info "伪装域名是一个真实可访问、支持 HTTPS 的网站；不是你的 VPS 域名。示例：www.microsoft.com"
   ask_input dest "新的伪装域名" "只填写网站域名，不要填写 https:// 或端口。" ""
   [[ "$dest" =~ ^[A-Za-z0-9.-]+$ && "$dest" != .* && "$dest" != *. && "$dest" != *..* ]] || { rm -f "$tmp" "$st"; ui_error "伪装目标域名格式无效"; return 1; }
   ask_input dp "目标网站端口" "通常为 443；直接回车使用默认端口。" "443"
   valid_port "$dp" || { rm -f "$tmp" "$st"; ui_error "目标网站端口无效"; return 1; }
   ask_input sni "客户端握手域名" "通常与伪装域名相同；直接回车即可使用上面的域名。" "$dest"
   [[ "$sni" =~ ^[A-Za-z0-9.-]+$ && "$sni" != .* && "$sni" != *. && "$sni" != *..* ]] || { rm -f "$tmp" "$st"; ui_error "TLS 握手域名格式无效"; return 1; }
   jq --arg t "$tag" --arg d "$dest:$dp" --arg s "$sni" '.inbounds|=map(if .tag==$t then (.streamSettings.realitySettings.dest=$d | .streamSettings.realitySettings.serverNames=[$s]) else . end)' "$CONF" >"$tmp"
   jq --arg t "$tag" --arg d "$dest" --arg s "$sni" --argjson dp "$dp" '.inbounds[$t].dest=$d|.inbounds[$t].dest_port=$dp|.inbounds[$t].sni=$s|.inbounds[$t].link=""' "$STATE_FILE" >"$st"
   ;;
  5)
   [[ "$tag" == tcp-reality-vision || "$tag" == xhttp-reality ]] || { rm -f "$tmp" "$st"; echo "此配置不是 REALITY"; return 1; }
   reality_keys; sid=$(openssl rand -hex 8)
   jq --arg t "$tag" --arg pk "$R_PRIV" --arg sid "$sid" '.inbounds|=map(if .tag==$t then (.streamSettings.realitySettings.privateKey=$pk | .streamSettings.realitySettings.shortIds=[$sid]) else . end)' "$CONF" >"$tmp"
   jq --arg t "$tag" --arg pbk "$R_PUB" --arg sid "$sid" '.inbounds[$t].pbk=$pbk|.inbounds[$t].sid=$sid|.inbounds[$t].link=""' "$STATE_FILE" >"$st"
   ;;
  6)
   [[ "$tag" == ws-nginx || "$tag" == xhttp-nginx ]] || { rm -f "$tmp" "$st"; echo "共享 Nginx 公网端口仅适用于 WS-Nginx / XHTTP-Nginx"; return 1; }
   oldport=$(jq -r '.nginx_port // 443' "$STATE_FILE")
   ui_title "========== 修改共享 Nginx 公网端口 ==========" >&2
   ui_info "WS-Nginx 和 XHTTP-Nginx 使用同一个公网 HTTPS 端口。" >&2
   ui_info "修改后会同步更新 Nginx 监听、HTTP 跳转和两种协议的客户端链接。" >&2
   ui_info "请确认新端口已在 VPS 防火墙和云安全组放行。" >&2
   ask_port_input value "Nginx 公网监听端口" "$oldport"
   valid_port "$value" || { rm -f "$tmp" "$st"; echo "端口无效，请输入 1–65535 之间的数字"; return 1; }
   value=$((10#$value))
   if [[ "$value" != "$oldport" ]]; then
     local port_lines port_processes
     port_lines=$(port_listener_lines "$value")
     if [[ -n "$port_lines" ]]; then
       port_processes=$(listener_processes "$value")
       if [[ "$port_processes" != "nginx" ]]; then
         printf '%s\n' "$port_lines" >&2
         rm -f "$tmp" "$st"; echo "新端口已被非 Nginx 服务占用，未修改任何配置"; return 1
       fi
     fi
   fi
   manager_txn_snapshot
   if ! jq --argjson p "$value" '.nginx_port=$p | (if .inbounds["ws-nginx"] then .inbounds["ws-nginx"].link="" else . end) | (if .inbounds["xhttp-nginx"] then .inbounds["xhttp-nginx"].link="" else . end)' "$STATE_FILE" >"$st" || ! install -m 600 "$st" "$STATE_FILE" || ! nginx_aggregate; then
     manager_txn_rollback; rm -f "$tmp" "$st"; echo "Nginx 公网端口修改失败，已尝试回滚"; return 1
   fi
   manager_txn_commit
   rm -f "$tmp" "$st"
   refresh_saved_links
   ui_ok "共享 Nginx 公网端口已更新为 $value"
   echo "当前配置的客户端链接："
   for local_tag in ws-nginx xhttp-nginx; do has "$local_tag" && make_saved_link "$local_tag"; done
   return 0
   ;;
  *) rm -f "$tmp" "$st"; echo "无效选项"; return 1;;
 esac
 if ! jq empty "$tmp" || ! jq -e '.inbounds|type=="object"' "$st" >/dev/null; then rm -f "$tmp" "$st"; echo "候选配置校验失败"; return 1; fi
 manager_txn_snapshot
 if ! apply_config <"$tmp"; then manager_txn_rollback; rm -f "$tmp" "$st"; return 1; fi
 if ! install -m 600 "$st" "$STATE_FILE"; then manager_txn_rollback; rm -f "$tmp" "$st"; return 1; fi
 rm -f "$tmp" "$st"
 if [[ "$tag" == ws-nginx || "$tag" == xhttp-nginx ]]; then
   if ! nginx_aggregate; then manager_txn_rollback; echo "Nginx 路由更新失败，已尝试回滚"; return 1; fi
 fi
 manager_txn_commit
 refresh_saved_links
 echo "[完成] 配置已修改；请重新导入客户端链接"
 make_saved_link "$tag"
}
mgr_remove(){
 mgr_select || return; has "$MGR_TAG" || { echo "配置未安装"; return 1; }
 read -rp "确认卸载 $MGR_NAME？[y/N] " confirm; [[ "$confirm" == [yY] ]] || return
 remove_v2 "$MGR_TAG"
}
apply_runtime_optimizations(){
 local confirm
 [[ -s "$CONF" ]] || { ui_error "Xray 配置文件不存在"; return 1; }
 ui_title "========== 应用 Xray DNS 与路由优化 =========="
 ui_info "将为现有入站补充流量嗅探，并设置 DNS、连接策略、直连解析和安全路由规则。"
 ui_warn "广告域名（geosite:category-ads-all）将由 blocked-ads 返回 HTTP 403 后关闭连接；私有 IP 与可识别的 BitTorrent 流量由 blocked 静默丢弃。"
 ui_warn "HTTP 403 是明文 HTTP 响应，不是对 HTTPS/TLS 流量注入标准 HTTPS 403；广告拦截依赖 geosite 数据与域名识别，不能保证拦截所有广告。"
 ui_warn "这可能影响广告域名访问、内网地址访问或 BT 使用。"
 ui_warn "bufferSize=10240 表示每个请求缓冲上限 10 MiB，并非整台 VPS 的总缓存上限。"
 read -rp "确认备份当前配置、校验并重启 Xray 应用这些设置？[y/N] " confirm
 [[ "$confirm" == [yY] ]] || { ui_info "已取消，当前服务未修改"; return 0; }
 if jq '.' "$CONF" | apply_config; then
   ui_ok "DNS、流量策略、入站嗅探和路由规则已应用"
 else
   ui_error "应用失败；请检查上方错误信息，脚本已尝试保留/恢复原配置"
   return 1
 fi
}
menu_v2(){
 local c
 while true; do
  clear 2>/dev/null || true; ui_title "Xray Dual Protocol OneKey"; ui_info "版本：$PROJECT_VERSION"; mgr_status
  ui_section "========== 配置安装 =========="; ui_info "安装前请确认域名已解析，所需端口已在 VPS 防火墙和云安全组放行"; ui_menu "1. 安装单项配置"; ui_menu "2. 按顺序安装全部七种"
  echo; ui_section "========== 配置管理 =========="; ui_menu "3. 查看所有配置"; ui_menu "4. 修改已有配置"; ui_menu "5. 卸载单项配置"; ui_menu "6. 输出客户端链接"; ui_menu "7. 显示二维码"
  echo; ui_section "========== 服务管理 =========="; ui_menu "8. 启动 / 停止 / 重启"; ui_menu "9. 查看运行日志"; ui_menu "10. 配置健康检查"
  echo; ui_section "========== 证书与备份 =========="; ui_menu "11. 证书状态与续期检查"; ui_menu "12. 备份配置"; ui_menu "13. 恢复配置"
  echo; ui_section "========== Xray 高级优化 =========="; ui_menu "14. 应用 DNS、流量嗅探与路由优化"; ui_menu "15. 更新 Xray-core"; ui_menu "16. 卸载 Xray-core"; echo; ui_menu "0. 退出"
  ui_prompt "请选择操作: "
  read -r c
  case "$c" in 1) mgr_install;; 2) all_v2;; 3) mgr_list;; 4) mgr_modify;; 5) mgr_remove;; 6) mgr_links;; 7) mgr_qr;; 8) mgr_services;; 9) mgr_logs;; 10) mgr_health;; 11) mgr_cert;; 12) mgr_backup;; 13) mgr_restore;; 14) apply_runtime_optimizations;; 15) mgr_update_core;; 16) mgr_uninstall_core;; 0) echo "退出管理菜单"; return 0;; *) echo "无效选项";; esac
  echo; read -rp "按回车返回主菜单..." _
 done
}
