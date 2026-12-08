#!/bin/sh

if [ "$(id -u)" = "0" ]; then
	echo "You should not be root"
	exit 0
fi

echo "#Reset microbin##################"
systemctl stop microbin.service
rm -rf /disk/admin/modules/microbin
mkdir /disk/admin/modules/microbin
# The install has only the binary (/usr/local/bin/microbin): the environment of the service written here
PASSWD=$(pwgen -s 16 1)
cat > /disk/admin/modules/microbin/.env <<EOF
export MICROBIN_PORT=8106
export MICROBIN_BIND="127.0.0.1"
export MICROBIN_DATA_DIR="/disk/admin/modules/microbin"
export MICROBIN_PUBLIC_PATH="https://microbin.$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json).maxi.cloud/"
export MICROBIN_ADMIN_USERNAME="admin"
export MICROBIN_ADMIN_PASSWORD="${PASSWD}"
export MICROBIN_DISABLE_TELEMETRY=true
export MICROBIN_DISABLE_UPDATE_CHECKING=true
EOF
chmod 600 /disk/admin/modules/microbin/.env
echo "{\"username\":\"admin\",\"password\":\"${PASSWD}\"}" > /disk/admin/modules/_config_/microbin.json
systemctl start microbin.service
systemctl enable microbin.service

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
