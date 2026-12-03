#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset navidrome##################"
PASSWD=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/" 12 1)

systemctl stop navidrome.service
rm -rf /disk/admin/modules/navidrome
mkdir -p /disk/admin/modules/navidrome/music
cat > /disk/admin/modules/navidrome/navidrome.toml << EOF
Address = "127.0.0.1"
Port = 8122
DataFolder = "/disk/admin/modules/navidrome"
MusicFolder = "/disk/admin/modules/navidrome/music"
EnableInsightsCollector = false
EOF
# The admin user is created with this password at the first start, when the database is empty
echo "ND_DEVAUTOCREATEADMINPASSWORD=${PASSWD}" > /disk/admin/modules/navidrome/env
chmod 600 /disk/admin/modules/navidrome/env
echo "{\"username\":\"admin\", \"password\":\"${PASSWD}\"}" > /disk/admin/modules/_config_/navidrome.json
chown admin:admin /disk/admin/modules/_config_/navidrome.json
chown -R admin:admin /disk/admin/modules/navidrome
systemctl start navidrome.service
systemctl enable navidrome.service

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
