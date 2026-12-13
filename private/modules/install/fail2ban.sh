#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

apt-get -y install fail2ban
# Requests through frpc or a local proxy come from 127.0.0.1 (never banned). 5 failures: several modules failing at once
# (denied, missing script) quickly reach 3 for the admin
cat > /etc/fail2ban/jail.d/defaults-debian.conf << EOF
[DEFAULT]
ignoreip = 127.0.0.1/8 ::1 162.227.165.66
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
logpath = /var/log/apache2/error.log
backend = polling
# Browsers fetch the web manifest (and a service worker update) without the cookies: denied by the module permission on
# every page load of a PWA module, they aren't failures of the visitor
ignoreregex = client denied by server configuration: \S*/(?:manifest\.json|[\w.-]*\.webmanifest|service-worker\.js|sw\.js)\b

[apache-badbots]
enabled = true
port    = http,https
logpath = /var/log/apache2/other_vhosts_access.log
backend = polling

[apache-noscript]
enabled = true
port    = http,https
logpath = /var/log/apache2/error.log
backend = polling
EOF
