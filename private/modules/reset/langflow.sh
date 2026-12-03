#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset langflow##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
PASSWD=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/" 12 1)
SECRET=$(tr -dc 'a-f0-9' < /dev/urandom | head -c 64)

systemctl stop langflow.service
rm -rf /disk/admin/modules/langflow
mkdir -p /disk/admin/modules/langflow
# The superuser is created at the first start
cat > /disk/admin/modules/langflow/env << EOF
LANGFLOW_CONFIG_DIR=/disk/admin/modules/langflow
LANGFLOW_DATABASE_URL=sqlite:////disk/admin/modules/langflow/langflow.db
LANGFLOW_AUTO_LOGIN=false
LANGFLOW_SUPERUSER=${CLOUDNAME}
LANGFLOW_SUPERUSER_PASSWORD=${PASSWD}
LANGFLOW_SECRET_KEY=${SECRET}
LANGFLOW_NEW_USER_IS_ACTIVE=false
DO_NOT_TRACK=true
EOF
chmod 600 /disk/admin/modules/langflow/env
echo "{\"username\":\"${CLOUDNAME}\", \"password\":\"${PASSWD}\"}" > /disk/admin/modules/_config_/langflow.json
chown admin:admin /disk/admin/modules/_config_/langflow.json
chown -R admin:admin /disk/admin/modules/langflow
systemctl start langflow.service
systemctl enable langflow.service

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
