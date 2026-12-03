#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset superset##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
EMAIL="admin@${CLOUDNAME}.maxi.cloud"
PASSWD=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/" 12 1)
SECRET=$(tr -dc 'a-f0-9' < /dev/urandom | head -c 64)

systemctl stop superset.service
rm -rf /disk/admin/modules/superset
mkdir -p /disk/admin/modules/superset
cat > /disk/admin/modules/superset/superset_config.py << EOF
SECRET_KEY = "${SECRET}"
SQLALCHEMY_DATABASE_URI = "sqlite:////disk/admin/modules/superset/superset.db?check_same_thread=false"
ENABLE_PROXY_FIX = True
EOF
chmod 600 /disk/admin/modules/superset/superset_config.py
chown -R admin:admin /disk/admin/modules/superset
B="SUPERSET_CONFIG_PATH=/disk/admin/modules/superset/superset_config.py SUPERSET_HOME=/disk/admin/modules/superset /usr/local/modules/superset/bin/superset"
cd /disk/admin/modules/superset
su admin -c "$B db upgrade" > /tmp/reset-superset-$(date +%s).log 2>&1
su admin -c "$B fab create-admin --username '${CLOUDNAME}' --firstname '${CLOUDNAME}' --lastname Admin --email '${EMAIL}' --password '${PASSWD}'" >> /tmp/reset-superset-$(date +%s).log 2>&1
su admin -c "$B init" >> /tmp/reset-superset-$(date +%s).log 2>&1
echo "{\"email\":\"${EMAIL}\", \"username\":\"${CLOUDNAME}\", \"password\":\"${PASSWD}\"}" > /disk/admin/modules/_config_/superset.json
chown admin:admin /disk/admin/modules/_config_/superset.json
systemctl start superset.service
systemctl enable superset.service

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
