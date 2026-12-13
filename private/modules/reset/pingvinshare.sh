#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset pingvinshare##################"
systemctl stop pingvinshare.service pingvinshare-backend.service
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
EMAIL="admin@${CLOUDNAME}.maxi.cloud"
PASSWD=$(pwgen -s 16 1)
# The admin account is the first one signed up (made below through the API)
rm -rf /disk/admin/modules/pingvinshare
mkdir -p /disk/admin/modules/pingvinshare/uploads
chown -R admin:admin /disk/admin/modules/pingvinshare
systemctl start pingvinshare-backend.service pingvinshare.service
systemctl enable pingvinshare-backend.service pingvinshare.service
for I in $(seq 60); do
	curl -s -o /dev/null -f http://127.0.0.1:8156/api/configs && break
	sleep 2
done
curl -s -X POST http://127.0.0.1:8156/api/auth/signUp -H "Content-Type: application/json" \
	-d "{\"email\":\"${EMAIL}\", \"username\":\"${CLOUDNAME}\", \"password\":\"${PASSWD}\"}" | grep -q '"isAdmin":true' || echo "pingvinshare: admin sign-up failed"
echo "{\"email\":\"${EMAIL}\", \"username\":\"${CLOUDNAME}\", \"password\":\"${PASSWD}\"}" > /disk/admin/modules/_config_/pingvinshare.json
chown admin:admin /disk/admin/modules/_config_/pingvinshare.json

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
