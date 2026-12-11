#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset gotify##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
PASSWD=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/" 12 1)

systemctl stop gotify.service
rm -rf /disk/admin/modules/gotify
mkdir -p /disk/admin/modules/gotify/data/images /disk/admin/modules/gotify/data/plugins
# The default user is only created at the first start, when the database is empty
cat > /disk/admin/modules/gotify/env << EOF
GOTIFY_SERVER_LISTENADDR=127.0.0.1
GOTIFY_SERVER_PORT=8127
GOTIFY_DATABASE_DIALECT=sqlite3
GOTIFY_DATABASE_CONNECTION=/disk/admin/modules/gotify/data/gotify.db
GOTIFY_UPLOADEDIMAGESDIR=/disk/admin/modules/gotify/data/images
GOTIFY_PLUGINSDIR=/disk/admin/modules/gotify/data/plugins
GOTIFY_DEFAULTUSER_NAME=${CLOUDNAME}
GOTIFY_DEFAULTUSER_PASS=${PASSWD}
GOTIFY_REGISTRATION=false
EOF
chmod 600 /disk/admin/modules/gotify/env
# The web app logs in with Basic auth (POST /auth/local/login), out of reach of the autologin post filter: AppRemoteUser
# (mod_app) sets Remote-User for the admin only, whose login request gets the real credentials
echo "RequestHeader set Authorization \"Basic $(printf '%s:%s' "${CLOUDNAME}" "${PASSWD}" | base64 -w 0)\" \"expr=-n req('Remote-User') && %{REQUEST_METHOD} == 'POST' && %{REQUEST_URI} == '/auth/local/login'\"" > /disk/admin/modules/gotify/apache2.conf
chmod 600 /disk/admin/modules/gotify/apache2.conf
echo "{\"username\":\"${CLOUDNAME}\", \"password\":\"${PASSWD}\"}" > /disk/admin/modules/_config_/gotify.json
chown admin:admin /disk/admin/modules/_config_/gotify.json
chown -R admin:admin /disk/admin/modules/gotify
chown root:root /disk/admin/modules/gotify/apache2.conf
systemctl start gotify.service
systemctl enable gotify.service

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
