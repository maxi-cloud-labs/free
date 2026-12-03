#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset kopia##################"
PASSWD=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/" 16 1)

systemctl stop kopia.service
rm -rf /disk/admin/modules/kopia
mkdir -p /disk/admin/modules/kopia/repository /disk/admin/modules/kopia/cache /disk/admin/modules/kopia/logs
# The web UI is only reachable through Apache2 (module permissions), the repository password protects the backups
echo "KOPIA_PASSWORD=${PASSWD}" > /disk/admin/modules/kopia/env
chmod 600 /disk/admin/modules/kopia/env
chown -R admin:admin /disk/admin/modules/kopia
su admin -c "KOPIA_PASSWORD='${PASSWD}' KOPIA_CACHE_DIRECTORY=/disk/admin/modules/kopia/cache KOPIA_LOG_DIR=/disk/admin/modules/kopia/logs /usr/local/bin/kopia repository create filesystem --path=/disk/admin/modules/kopia/repository --config-file=/disk/admin/modules/kopia/repository.config" > /tmp/reset-kopia-$(date +%s).log 2>&1
echo "{\"password\":\"${PASSWD}\"}" > /disk/admin/modules/_config_/kopia.json
chown admin:admin /disk/admin/modules/_config_/kopia.json
systemctl start kopia.service
systemctl enable kopia.service

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
