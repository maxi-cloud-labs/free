#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset photoprism##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
PASSWD=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/" 12 1)

systemctl stop photoprism.service
rm -rf /disk/admin/modules/photoprism
mkdir -p /disk/admin/modules/photoprism/storage /disk/admin/modules/photoprism/originals /disk/admin/modules/photoprism/import
# The admin user is created with this password at the first start
cat > /disk/admin/modules/photoprism/env << EOF
PHOTOPRISM_ADMIN_USER=${CLOUDNAME}
PHOTOPRISM_ADMIN_PASSWORD=${PASSWD}
PHOTOPRISM_SITE_URL=https://photoprism.${CLOUDNAME}.maxi.cloud/
EOF
chmod 600 /disk/admin/modules/photoprism/env
echo "{\"username\":\"${CLOUDNAME}\", \"password\":\"${PASSWD}\"}" > /disk/admin/modules/_config_/photoprism.json
chown admin:admin /disk/admin/modules/_config_/photoprism.json
chown -R admin:admin /disk/admin/modules/photoprism
systemctl start photoprism.service
systemctl enable photoprism.service

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
