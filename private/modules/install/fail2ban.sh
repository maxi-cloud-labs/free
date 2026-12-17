#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

apt-get -y install fail2ban
# Requests through frpc or a local proxy come from 127.0.0.1 (never banned). 5 failures: several modules failing at once
# (denied, missing script) quickly reach 3 for the admin
# Web jails use nftables-page: a banned address gets the block page instead of a silent failure
cat > /etc/fail2ban/jail.d/defaults-debian.conf << EOF
[DEFAULT]
ignoreip = 127.0.0.1/8 ::1
bantime  = 1h
findtime = 10m
maxretry = 5
banaction = nftables
banaction_allports = nftables[type=allports]
backend = systemd

[sshd]
enabled = true

[apache-auth]
enabled = true
port    = http,https
banaction = nftables-page
logpath = /var/log/apache2/error.log
backend = polling
# Browsers fetch the web manifest (and a service worker update) without the cookies: denied by the module permission on
# every page load of a PWA module, they aren't failures of the visitor
ignoreregex = client denied by server configuration: \S*/(?:manifest\.json|[\w.-]*\.webmanifest|service-worker\.js|sw\.js)\b

[apache-badbots]
enabled = true
port    = http,https
banaction = nftables-page
logpath = /var/log/apache2/other_vhosts_access.log
backend = polling

[apache-noscript]
enabled = true
port    = http,https
banaction = nftables-page
logpath = /var/log/apache2/error.log
backend = polling
EOF

# Same as nftables, plus a nat chain redirecting a banned address on 80/443 to the block page (8097/8098). The redirect
# happens in prerouting, before the reject rule of f2b-chain (ports 80, 443), which stays as the fallback
cat > /etc/fail2ban/action.d/nftables-page.conf << 'EOF'
[INCLUDES]
before = nftables.conf

[Definition]
_page_list = <nftables> -a list chain <table_family> <table> <page_chain>
actionstart = %(known/actionstart)s
              <nftables> -- add chain <table_family> <table> <page_chain> \{ type nat hook prerouting priority -101 \; \}
              <nftables> add rule <table_family> <table> <page_chain> <addr_family> saddr @<addr_set> tcp dport 80 redirect to :8097
              <nftables> add rule <table_family> <table> <page_chain> <addr_family> saddr @<addr_set> tcp dport 443 redirect to :8098
# The page rules use the set: delete them before nftables deletes it
actionstop = { %(_page_list)s | %(_nft_get_handle_id)s; } | while read -r hdl; do
             <nftables> delete rule <table_family> <table> <page_chain> $hdl; done
             %(known/actionstop)s

[Init]
page_chain = f2b-page
EOF

# Block page: every URL answers 403 with the explanation. Own logs, so the page is neither seen by apache-auth (error.log)
# nor by apache-badbots (other_vhosts_access.log). Same certificate as the main vhost
rm -rf "$DIR"
mkdir -p "$DIR"
cat > "$DIR/banned.php" << 'EOF'
<?php
http_response_code(403);
header("Cache-Control: no-store");
$ip = htmlspecialchars($_SERVER["REMOTE_ADDR"] ?? "");
?><!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Access temporarily blocked</title>
</head>
<body style="margin:0; min-height:100vh; display:flex; align-items:center; justify-content:center; background:#020617; color:#e2e8f0; font-family:system-ui, sans-serif;">
<div style="max-width:32rem; margin:1.5rem; padding:1.5rem; border:1px solid rgba(255,255,255,0.1); border-radius:1rem; background:#0f172a;">
<h1 style="margin-top:0; font-size:1.4rem;">Access temporarily blocked</h1>
<p>Too many failed attempts came from your address <b><?=$ip;?></b>. For your security, it is blocked for 1 hour.</p>
<p>If this is you, wait and try again later, or unblock this address from another device with the Fail2Ban UI app.</p>
</div>
</body>
</html>
EOF
cat > /etc/apache2/conf-available/fail2ban-page.conf << 'EOF'
# Block page of fail2ban: nftables-page redirects banned addresses here (80 to 8097, 443 to 8098)
Listen 8097
<IfModule ssl_module>
	Listen 8098
</IfModule>
<Directory /usr/local/modules/fail2ban>
	Require all granted
</Directory>
<VirtualHost *:8097>
	DocumentRoot /usr/local/modules/fail2ban
	RewriteEngine On
	RewriteRule ^ /banned.php [L]
	ErrorLog /var/log/apache2/fail2ban-page-error.log
	CustomLog /var/log/apache2/fail2ban-page.log combined
</VirtualHost>
<IfModule ssl_module>
<VirtualHost *:8098>
	DocumentRoot /usr/local/modules/fail2ban
	RewriteEngine On
	RewriteRule ^ /banned.php [L]
	ErrorLog /var/log/apache2/fail2ban-page-error.log
	CustomLog /var/log/apache2/fail2ban-page.log combined
	Include /usr/local/modules/apache2/options-ssl-apache.conf
	SSLCertificateFile /disk/admin/modules/letsencrypt/fullchain.pem
	SSLCertificateKeyFile /disk/admin/modules/letsencrypt/privkey.pem
</VirtualHost>
</IfModule>
EOF
a2enconf fail2ban-page
