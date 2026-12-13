#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset audiobookshelf##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
EMAIL="admin@${CLOUDNAME}.maxi.cloud"
PASSWD=$(pwgen -s 16 1)
systemctl stop audiobookshelf.service
rm -rf /disk/admin/modules/audiobookshelf
mkdir -p /disk/admin/modules/audiobookshelf/config /disk/admin/modules/audiobookshelf/metadata /disk/admin/modules/audiobookshelf/audiobooks
chown -R admin:admin /disk/admin/modules/audiobookshelf
systemctl start audiobookshelf.service
systemctl enable audiobookshelf.service
# The root user (the page of the first start)
for I in $(seq 60); do
	curl -s -o /dev/null -f http://127.0.0.1:8092/healthcheck && break
	sleep 2
done
curl -s -o /dev/null -w "%{http_code}" -X POST http://127.0.0.1:8092/init -H "Content-Type: application/json" \
	-d "{\"newRoot\":{\"username\":\"${CLOUDNAME}\",\"password\":\"${PASSWD}\"}}" | grep -q "^200" || echo "audiobookshelf: root user failed"
echo "{\"username\":\"${CLOUDNAME}\", \"email\":\"${EMAIL}\", \"password\":\"${PASSWD}\"}" > /disk/admin/modules/_config_/audiobookshelf.json
chown admin:admin /disk/admin/modules/_config_/audiobookshelf.json

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
