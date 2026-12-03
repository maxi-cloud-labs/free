#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset psitransfer##################"
PASSWD=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/" 12 1)

systemctl stop psitransfer.service
rm -rf /disk/admin/modules/psitransfer
mkdir -p /disk/admin/modules/psitransfer/data
# Upload is protected by Apache2 (module permissions), the admin page (/admin) by its password
echo "PSITRANSFER_ADMIN_PASS=${PASSWD}" > /disk/admin/modules/psitransfer/env
chmod 600 /disk/admin/modules/psitransfer/env
echo "{\"password\":\"${PASSWD}\"}" > /disk/admin/modules/_config_/psitransfer.json
chown admin:admin /disk/admin/modules/_config_/psitransfer.json
chown -R admin:admin /disk/admin/modules/psitransfer
systemctl start psitransfer.service
systemctl enable psitransfer.service

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
