#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset gitea##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
EMAIL="admin@${CLOUDNAME}.maxi.cloud"
PASSWD=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/" 12 1)

systemctl stop gitea.service
rm -rf /disk/admin/modules/gitea
mkdir -p /disk/admin/modules/gitea
cat > /disk/admin/modules/gitea/app.ini << EOF
APP_NAME = Gitea of ${CLOUDNAME}
RUN_USER = admin
RUN_MODE = prod
WORK_PATH = /disk/admin/modules/gitea

[server]
PROTOCOL = http
HTTP_ADDR = 127.0.0.1
HTTP_PORT = 8125
ROOT_URL = https://gitea.${CLOUDNAME}.maxi.cloud/
DISABLE_SSH = true
OFFLINE_MODE = true

[database]
DB_TYPE = sqlite3
PATH = /disk/admin/modules/gitea/data/gitea.db

[security]
INSTALL_LOCK = true

[service]
DISABLE_REGISTRATION = true

[log]
MODE = console
LEVEL = warn
EOF
chown -R admin:admin /disk/admin/modules/gitea
cd /disk/admin/modules/gitea
su admin -c "/usr/local/bin/gitea --config /disk/admin/modules/gitea/app.ini --work-path /disk/admin/modules/gitea migrate" > /dev/null
su admin -c "/usr/local/bin/gitea --config /disk/admin/modules/gitea/app.ini --work-path /disk/admin/modules/gitea admin user create --admin --username '${CLOUDNAME}' --password '${PASSWD}' --email '${EMAIL}' --must-change-password=false"
echo "{\"email\":\"${EMAIL}\", \"username\":\"${CLOUDNAME}\", \"password\":\"${PASSWD}\"}" > /disk/admin/modules/_config_/gitea.json
chown admin:admin /disk/admin/modules/_config_/gitea.json
systemctl start gitea.service
systemctl enable gitea.service

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
