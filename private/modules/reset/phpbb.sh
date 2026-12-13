#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset phpbb##################"
DATE=$(date +%s)
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
EMAIL="admin@${CLOUDNAME}.maxi.cloud"
PASSWD=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/" 12 1)

rm -rf /disk/admin/modules/phpbb
mkdir -p /disk/admin/modules/phpbb
cd /usr/local/modules/phpbb
cp -a cache.bak /disk/admin/modules/phpbb/cache
cp -a files.bak /disk/admin/modules/phpbb/files
cp -a store.bak /disk/admin/modules/phpbb/store
cp -a images/avatars/upload.bak /disk/admin/modules/phpbb/avatars
touch /disk/admin/modules/phpbb/config.php
chown -R www-data:admin /disk/admin/modules/phpbb

CONF=$(mktemp)
cat > $CONF << EOF
installer:
    admin:
        name: ${CLOUDNAME}
        password: "${PASSWD}"
        email: ${EMAIL}
    board:
        lang: en
        name: Forum of ${CLOUDNAME}
        description: Forum of ${CLOUDNAME}
    database:
        dbms: sqlite3
        dbhost: /disk/admin/modules/phpbb/phpbb.sqlite3
        dbport: ~
        dbuser: ~
        dbpasswd: ~
        dbname: ~
        table_prefix: phpbb_
    email:
        enabled: false
    server:
        cookie_secure: false
        server_protocol: https://
        force_server_vars: false
        server_name: phpbb.${CLOUDNAME}.maxi.cloud
        server_port: 443
        script_path: /
    extensions: []
EOF
chmod 644 $CONF
rm -rf install
cp -a install.bak install
chown -R www-data:admin install
sudo -u www-data php install/phpbbcli.php install $CONF > /tmp/reset-phpbb-${DATE}.log 2>&1
rm -rf install $CONF

echo "{\"email\":\"${EMAIL}\", \"username\":\"${CLOUDNAME}\", \"password\":\"${PASSWD}\"}" > /disk/admin/modules/_config_/phpbb.json
chown admin:admin /disk/admin/modules/_config_/phpbb.json

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
