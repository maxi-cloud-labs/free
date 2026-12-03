#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset grafana##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
EMAIL="admin@${CLOUDNAME}.maxi.cloud"
PASSWD=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/" 12 1)
SECRET=$(tr -dc 'a-f0-9' < /dev/urandom | head -c 32)

systemctl stop grafana.service
rm -rf /disk/admin/modules/grafana
mkdir -p /disk/admin/modules/grafana/data /disk/admin/modules/grafana/logs /disk/admin/modules/grafana/plugins /disk/admin/modules/grafana/provisioning
cat > /disk/admin/modules/grafana/grafana.ini << EOF
[paths]
data = /disk/admin/modules/grafana/data
logs = /disk/admin/modules/grafana/logs
plugins = /disk/admin/modules/grafana/plugins
provisioning = /disk/admin/modules/grafana/provisioning

[server]
http_addr = 127.0.0.1
http_port = 8124

[database]
type = sqlite3

[security]
admin_user = ${CLOUDNAME}
admin_email = ${EMAIL}
secret_key = ${SECRET}

[analytics]
reporting_enabled = false
check_for_updates = false
check_for_plugin_updates = false
EOF
# The admin password is only applied at the first start, when the database is created
echo "GF_SECURITY_ADMIN_PASSWORD=${PASSWD}" > /disk/admin/modules/grafana/env
chmod 600 /disk/admin/modules/grafana/env /disk/admin/modules/grafana/grafana.ini
echo "{\"email\":\"${EMAIL}\", \"username\":\"${CLOUDNAME}\", \"password\":\"${PASSWD}\"}" > /disk/admin/modules/_config_/grafana.json
chown admin:admin /disk/admin/modules/_config_/grafana.json
chown -R admin:admin /disk/admin/modules/grafana
systemctl start grafana.service
systemctl enable grafana.service

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
