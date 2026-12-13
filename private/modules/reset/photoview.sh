#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset photoview##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
EMAIL="admin@${CLOUDNAME}.maxi.cloud"
PASSWD=$(pwgen -s 16 1)
systemctl stop photoview.service
rm -rf /disk/admin/modules/photoview
mkdir -p /disk/admin/modules/photoview/cache /disk/admin/modules/photoview/photos
chown -R admin:admin /disk/admin/modules/photoview
systemctl start photoview.service
systemctl enable photoview.service
# The initial setup (admin and photo path)
for I in $(seq 60); do
	curl -s -o /dev/null -f http://127.0.0.1:8154/ && break
	sleep 2
done
curl -s -X POST http://127.0.0.1:8154/api/graphql -H "Content-Type: application/json" \
	-d "{\"query\":\"mutation { initialSetupWizard(username: \\\"${CLOUDNAME}\\\", password: \\\"${PASSWD}\\\", rootPath: \\\"/disk/admin/modules/photoview/photos\\\") { success } }\"}" | grep -q '"success":true' || echo "photoview: initial setup failed"
echo "{\"username\":\"${CLOUDNAME}\", \"email\":\"${EMAIL}\", \"password\":\"${PASSWD}\"}" > /disk/admin/modules/_config_/photoview.json
chown admin:admin /disk/admin/modules/_config_/photoview.json

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
