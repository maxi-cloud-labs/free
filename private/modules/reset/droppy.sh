#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset droppy##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
EMAIL="admin@${CLOUDNAME}.maxi.cloud"
PASSWD=$(pwgen -s 16 1)
systemctl stop droppy.service
rm -rf /disk/admin/modules/droppy
mkdir -p /disk/admin/modules/droppy/config /disk/admin/modules/droppy/files
cat > /disk/admin/modules/droppy/config/config.json << EOF
{
	"listeners": [
		{ "host": ["127.0.0.1"], "port": 8136, "protocol": "http" }
	],
	"public": false,
	"updateInterval": 0
}
EOF
chown -R admin:admin /disk/admin/modules/droppy
# droppy add writes the user to db.json and doesn't exit
su admin -c "timeout 20 /usr/local/modules/droppy/node_modules/.bin/droppy add '${CLOUDNAME}' '${PASSWD}' p -c /disk/admin/modules/droppy/config" > /dev/null
echo "{\"username\":\"${CLOUDNAME}\", \"email\":\"${EMAIL}\", \"password\":\"${PASSWD}\"}" > /disk/admin/modules/_config_/droppy.json
chown admin:admin /disk/admin/modules/_config_/droppy.json
systemctl start droppy.service
systemctl enable droppy.service

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
