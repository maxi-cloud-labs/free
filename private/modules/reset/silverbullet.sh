#!/bin/sh

if [ "$(id -u)" = "0" ]; then
	echo "You should not be root"
	exit 0
fi

echo "#Reset silverbullet##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
EMAIL="admin@${CLOUDNAME}.maxi.cloud"
PASSWD=$(pwgen -s 16 1)
systemctl stop silverbullet.service
rm -rf /disk/admin/modules/silverbullet
mkdir /disk/admin/modules/silverbullet
chown admin:admin /disk/admin/modules/silverbullet
systemctl start silverbullet.service
systemctl enable silverbullet.service

# The first-run wizard (/.setup/): the admin and one space (personal kit) in notes
for I in $(seq 60); do
	curl -s -o /dev/null -f http://127.0.0.1:8121/.setup/api/status && break
	sleep 1
done
curl -s -X POST http://127.0.0.1:8121/.setup/api/complete -H "Content-Type: application/json" \
	-d "{\"primaryUrl\":\"https://silverbullet.${CLOUDNAME}.maxi.cloud\", \"adminUsername\":\"${CLOUDNAME}\", \"adminPassword\":\"${PASSWD}\", \"adminFullName\":\"${CLOUDNAME}\", \"adminEmail\":\"${EMAIL}\", \"space\":{\"name\":\"Notes\", \"prefix\":\"/\", \"folder\":\"/disk/admin/modules/silverbullet/notes\", \"revisions\":\"managed\", \"starter\":{\"type\":\"kit\", \"id\":\"personal-space\"}}}" | grep -q '"ok"' || echo "silverbullet: setup failed"
echo "{\"username\":\"${CLOUDNAME}\", \"email\":\"${EMAIL}\", \"password\":\"${PASSWD}\"}" > /disk/admin/modules/_config_/silverbullet.json
chown admin:admin /disk/admin/modules/_config_/silverbullet.json

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
