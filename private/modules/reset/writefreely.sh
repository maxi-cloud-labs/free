#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset writefreely##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
PASSWD=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/" 12 1)

systemctl stop writefreely.service
rm -rf /disk/admin/modules/writefreely
mkdir -p /disk/admin/modules/writefreely/keys
cat > /disk/admin/modules/writefreely/config.ini << EOF
[server]
bind = 127.0.0.1
port = 8128
templates_parent_dir = /usr/local/modules/writefreely
static_parent_dir = /usr/local/modules/writefreely
pages_parent_dir = /usr/local/modules/writefreely
keys_parent_dir = /disk/admin/modules/writefreely

[database]
type = sqlite3
filename = /disk/admin/modules/writefreely/writefreely.db

[app]
site_name = Blog of ${CLOUDNAME}
host = https://writefreely.${CLOUDNAME}.maxi.cloud
theme = write
single_user = true
open_registration = false
federation = false
EOF
chown -R admin:admin /disk/admin/modules/writefreely
cd /usr/local/modules/writefreely
W="/usr/local/modules/writefreely/writefreely -c /disk/admin/modules/writefreely/config.ini"
su admin -c "$W --gen-keys && $W --init-db && $W --create-admin '${CLOUDNAME}:${PASSWD}'"
echo "{\"username\":\"${CLOUDNAME}\", \"password\":\"${PASSWD}\"}" > /disk/admin/modules/_config_/writefreely.json
chown admin:admin /disk/admin/modules/_config_/writefreely.json
systemctl start writefreely.service
systemctl enable writefreely.service

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
