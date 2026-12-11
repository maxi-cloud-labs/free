#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset freshrss##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
EMAIL="admin@${CLOUDNAME}.maxi.cloud"
PASSWD=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/" 12 1)
# The user of FreshRSS is the cloud name: its REMOTE_USER from AppRemoteUser user (mod_app)
USERNAME=${CLOUDNAME}

rm -rf /disk/admin/modules/freshrss
mkdir -p /disk/admin/modules/freshrss
cp -a /usr/local/modules/freshrss/data.bak /disk/admin/modules/freshrss/data
chown -R www-data:admin /disk/admin/modules/freshrss
cd /usr/local/modules/freshrss
# The password is hashed in the browser (no autologin form): http_auth, the admin is logged in by Apache2 (REMOTE_USER), other
# users of the cloud have no access
sudo -u www-data php cli/do-install.php --default-user "${USERNAME}" --auth-type http_auth --environment production --base-url "https://freshrss.${CLOUDNAME}.maxi.cloud" --title "FreshRSS of ${CLOUDNAME}" --db-type sqlite > /tmp/reset-freshrss-$(date +%s).log 2>&1
sudo -u www-data php cli/create-user.php --user "${USERNAME}" --password "${PASSWD}" --email "${EMAIL}" >> /tmp/reset-freshrss-$(date +%s).log 2>&1
echo "{\"email\":\"${EMAIL}\", \"username\":\"${USERNAME}\", \"password\":\"${PASSWD}\"}" > /disk/admin/modules/_config_/freshrss.json
chown admin:admin /disk/admin/modules/_config_/freshrss.json

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
