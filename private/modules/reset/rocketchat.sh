#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset rocketchat##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
PRIMARY="${CLOUDNAME}.maxi.cloud"
EMAIL="admin@${PRIMARY}"
PASSWD=$(pwgen -s 14 1)
DBPASS=$(pwgen -s 16 1)
MONGOPASS=$(jq -r ".password" /disk/admin/modules/_config_/mongodb.json)
D=/disk/admin/modules/rocketchat

systemctl stop rocketchat.service
# The replica set rs0 of the mongodb module (Rocket.Chat needs change streams), once it is primary
systemctl start mongodb.service
for I in $(seq 30); do
	mongosh --quiet --host 127.0.0.1 -u admin --password="$MONGOPASS" --authenticationDatabase admin --eval "rs.status().myState" 2> /dev/null | grep -q "^1$" && break
	sleep 1
done
mongosh --quiet --host 127.0.0.1 -u admin --password="$MONGOPASS" --authenticationDatabase admin > /dev/null << EOF
use rocketchat
// dropDatabase needs dbAdminAnyDatabase (not a role of admin): the collections, one by one
db.getCollectionNames().forEach(function (c) { db.getCollection(c).drop() })
if (db.getUser("rocketchatuser")) db.dropUser("rocketchatuser")
db.createUser({ user: "rocketchatuser", pwd: "${DBPASS}", roles: [{ role: "readWrite", db: "rocketchat" }, { role: "dbAdmin", db: "rocketchat" }] })
EOF

rm -rf $D
mkdir -p $D
# The admin is created at the first start (ADMIN_*), the setup wizard and the registration are off
cat > $D/env << EOF
MONGO_URL=mongodb://rocketchatuser:${DBPASS}@127.0.0.1:27017/rocketchat?replicaSet=rs0&authSource=rocketchat
ROOT_URL=https://rocketchat.${PRIMARY}
PORT=3100
BIND_IP=127.0.0.1
ADMIN_USERNAME=${CLOUDNAME}
ADMIN_PASS=${PASSWD}
ADMIN_EMAIL=${EMAIL}
OVERWRITE_SETTING_Show_Setup_Wizard=completed
OVERWRITE_SETTING_Accounts_RegistrationForm=Disabled
OVERWRITE_SETTING_Statistics_reporting=false
OVERWRITE_SETTING_Accounts_iframe_enabled=true
OVERWRITE_SETTING_Accounts_iframe_url=https://rocketchat.${PRIMARY}/home
OVERWRITE_SETTING_Accounts_Iframe_api_url=https://rocketchat.${PRIMARY}/_rclogin.php
OVERWRITE_SETTING_Accounts_Iframe_api_method=GET
EOF
chmod 600 $D/env
chown -R admin:admin $D
echo "{\"username\":\"${CLOUDNAME}\", \"email\":\"${EMAIL}\", \"password\":\"${PASSWD}\", \"dbname\":\"rocketchat\", \"dbuser\":\"rocketchatuser\", \"dbpass\":\"${DBPASS}\"}" > /disk/admin/modules/_config_/rocketchat.json
chown admin:admin /disk/admin/modules/_config_/rocketchat.json
systemctl reset-failed rocketchat.service 2> /dev/null
systemctl start rocketchat.service
systemctl enable rocketchat.service

# Automatic login of the admin (the password goes digested over DDP: no form autologin). The iframe auth of Rocket.Chat
# (Accounts_Iframe_api_url) fetches /_rclogin.php with the cookies of the visitor: it answers a personal access token of
# the admin when mod_app has set Remote-User (AppRemoteUser header: the admin only, the header of the client removed), {}
# otherwise (the login form). The token is in the Apache config (root only)
for I in $(seq 60); do
	R=$(curl -s http://127.0.0.1:3100/api/v1/login -H "Content-Type: application/json" -d "{\"user\":\"${CLOUDNAME}\",\"password\":\"${PASSWD}\"}")
	[ "$(echo "$R" | jq -r .status 2> /dev/null)" = "success" ] && break
	sleep 3
done
# The 2FA of the token creation: the password fallback (its sha-256)
TOKEN=$(curl -s http://127.0.0.1:3100/api/v1/users.generatePersonalAccessToken -H "Content-Type: application/json" \
	-H "X-Auth-Token: $(echo "$R" | jq -r .data.authToken)" -H "X-User-Id: $(echo "$R" | jq -r .data.userId)" \
	-H "x-2fa-code: $(printf %s "${PASSWD}" | sha256sum | cut -d " " -f 1)" -H "x-2fa-method: password" \
	-d '{"tokenName":"maxi","bypassTwoFactor":true}' | jq -r ".token // empty")
[ -n "$TOKEN" ] || echo "rocketchat: token creation failed"
cat > $D/rclogin.php << 'PHPEOF'
<?php
header("Content-Type: application/json");
header("Cache-Control: no-store");
if (empty($_SERVER["HTTP_REMOTE_USER"]) || empty($_SERVER["RCLOGIN_TOKEN"])) {
	echo "{}";
	exit;
}
echo json_encode(["loginToken" => $_SERVER["RCLOGIN_TOKEN"]]);
PHPEOF
cat > $D/apache2.conf << APACHEEOF
ProxyPass /_rclogin.php !
Alias /_rclogin.php $D/rclogin.php
<Location /_rclogin.php>
	SetEnv RCLOGIN_TOKEN ${TOKEN}
</Location>
<Directory $D>
	<Files rclogin.php>
		Require all granted
	</Files>
</Directory>
APACHEEOF
chown root:root $D/rclogin.php $D/apache2.conf
chmod 644 $D/rclogin.php
chmod 600 $D/apache2.conf

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
