#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset mattermost##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
EMAIL="admin@${CLOUDNAME}.maxi.cloud"
PASSWD=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/" 12 1)
DBPASSP=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/," 12 1)

systemctl stop mattermost.service
# The password of postgres (md5 for local connections once the postgresql module is set up)
export PGPASSWORD=$(jq -r ".password // empty" /disk/admin/modules/_config_/postgresql.json 2> /dev/null)
su postgres -c "psql" << EOF
DROP DATABASE IF EXISTS mattermostdb;
DROP USER IF EXISTS mattermostuser;
CREATE USER mattermostuser WITH ENCRYPTED PASSWORD '${DBPASSP}';
CREATE DATABASE mattermostdb OWNER mattermostuser;
\q
EOF

rm -rf /disk/admin/modules/mattermost
mkdir -p /disk/admin/modules/mattermost/data /disk/admin/modules/mattermost/logs /disk/admin/modules/mattermost/plugins /disk/admin/modules/mattermost/clientplugins
cp -a /usr/local/modules/mattermost/config.bak /disk/admin/modules/mattermost/config
CONF=/disk/admin/modules/mattermost/config/config.json
jq --arg url "https://mattermost.${CLOUDNAME}.maxi.cloud" --arg dsn "postgres://mattermostuser:${DBPASSP}@localhost:5432/mattermostdb?sslmode=disable&connect_timeout=10" '.ServiceSettings.SiteURL=$url | .ServiceSettings.ListenAddress="127.0.0.1:8147" | .SqlSettings.DriverName="postgres" | .SqlSettings.DataSource=$dsn | .FileSettings.Directory="/disk/admin/modules/mattermost/data/" | .LogSettings.FileLocation="/disk/admin/modules/mattermost/logs" | .PluginSettings.Directory="/disk/admin/modules/mattermost/plugins" | .PluginSettings.ClientDirectory="/disk/admin/modules/mattermost/clientplugins" | .TeamSettings.EnableOpenServer=false | .LogSettings.EnableDiagnostics=false | .ServiceSettings.EnableLocalMode=true | .ServiceSettings.EnableDesktopLandingPage=false | .ServiceSettings.LocalModeSocketLocation="/disk/admin/modules/mattermost/mattermost_local.socket"' $CONF > $CONF.new && mv $CONF.new $CONF
chmod 600 $CONF
chown -R admin:admin /disk/admin/modules/mattermost
cd /usr/local/modules/mattermost
systemctl start mattermost.service
systemctl enable mattermost.service
# The first user (system admin), through the local mode socket once the server is up
for I in $(seq 30); do
	[ -S /disk/admin/modules/mattermost/mattermost_local.socket ] && break
	sleep 2
done
MMCTL="MMCTL_LOCAL_SOCKET_PATH=/disk/admin/modules/mattermost/mattermost_local.socket bin/mmctl --local"
su admin -c "$MMCTL user create --system-admin --email '${EMAIL}' --username '${CLOUDNAME}' --password '${PASSWD}'" > /tmp/reset-mattermost-$(date +%s).log 2>&1
# A first team with the admin in it: the login lands in it, not in the workspace wizard
su admin -c "$MMCTL team create --name '${CLOUDNAME}' --display-name '${CLOUDNAME}' && $MMCTL team users add '${CLOUDNAME}' '${CLOUDNAME}'" >> /tmp/reset-mattermost-$(date +%s).log 2>&1
echo "{\"email\":\"${EMAIL}\", \"username\":\"${CLOUDNAME}\", \"password\":\"${PASSWD}\", \"dbname\":\"mattermostdb\", \"dbuser\":\"mattermostuser\", \"dbpass\":\"${DBPASSP}\"}" > /disk/admin/modules/_config_/mattermost.json
chown admin:admin /disk/admin/modules/_config_/mattermost.json

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
