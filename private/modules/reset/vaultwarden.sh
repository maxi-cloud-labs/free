#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset vaultwarden##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
TOKEN=$(pwgen -s 32 1)

systemctl stop vaultwarden.service
rm -rf /disk/admin/modules/vaultwarden
mkdir -p /disk/admin/modules/vaultwarden/data
HASH=$(echo "${TOKEN}" | /usr/local/bin/vaultwarden hash --preset owasp 2>/dev/null | sed -n "s/^ADMIN_TOKEN='\(.*\)'$/\1/p")
# Signups are open: the module is only reachable by the users of the cloud (Apache2 module permissions)
cat > /disk/admin/modules/vaultwarden/env << EOF
DATA_FOLDER=/disk/admin/modules/vaultwarden/data
WEB_VAULT_FOLDER=/usr/local/modules/vaultwarden/web-vault
ROCKET_ADDRESS=127.0.0.1
ROCKET_PORT=8143
DOMAIN=https://vaultwarden.${CLOUDNAME}.maxi.cloud
SIGNUPS_ALLOWED=true
ADMIN_TOKEN='${HASH:-$TOKEN}'
EOF
chmod 600 /disk/admin/modules/vaultwarden/env
echo "{\"token\":\"${TOKEN}\"}" > /disk/admin/modules/_config_/vaultwarden.json
chown admin:admin /disk/admin/modules/_config_/vaultwarden.json
chown -R admin:admin /disk/admin/modules/vaultwarden
systemctl start vaultwarden.service
systemctl enable vaultwarden.service

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
