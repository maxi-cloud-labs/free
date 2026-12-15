#!/bin/sh

if [ "$(id -u)" = "0" ]; then
	echo "You should not be root"
	exit 0
fi

echo "#Reset zeroclaw##################"
systemctl stop zeroclaw.service
rm -rf /disk/admin/modules/zeroclaw
mkdir -p /disk/admin/modules/zeroclaw/workspace
# The gateway listens on 127.0.0.1, behind Apache and the maxi login (admin): no pairing code (a new one-time code at each
# start, then a bearer token in the browser)
cat > /disk/admin/modules/zeroclaw/config.toml << EOF
schema_version = 4

[tools]
optional = ["*"]

[gateway]
require_pairing = false
EOF
# Before ZEROCLAW_CONFIG_DIR (services/zeroclaw.service): its state in ~/.zeroclaw
rm -rf /disk/admin/.zeroclaw
systemctl start zeroclaw.service
systemctl enable zeroclaw.service

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
