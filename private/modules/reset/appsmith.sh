#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset appsmith##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
PRIMARY="${CLOUDNAME}.maxi.cloud"
EMAIL="admin@${PRIMARY}"
PASSWD=$(pwgen -s 14 1)a1
DBPASS=$(pwgen -s 16 1)
MONGOPASS=$(jq -r ".password" /disk/admin/modules/_config_/mongodb.json)
D=/disk/admin/modules/appsmith
SERVICES="appsmith.service appsmithrts.service"

systemctl stop $SERVICES
# The replica set rs0 of the mongodb module (transactions, change streams), once it is primary
systemctl start mongodb.service
for I in $(seq 30); do
	mongosh --quiet --host 127.0.0.1 -u admin --password="$MONGOPASS" --authenticationDatabase admin --eval "rs.status().myState" 2> /dev/null | grep -q "^1$" && break
	sleep 1
done
mongosh --quiet --host 127.0.0.1 -u admin --password="$MONGOPASS" --authenticationDatabase admin > /dev/null << EOF
use appsmith
// dropDatabase needs dbAdminAnyDatabase (not a role of admin): the collections, one by one
db.getCollectionNames().forEach(function (c) { db.getCollection(c).drop() })
if (db.getUser("appsmithuser")) db.dropUser("appsmithuser")
db.createUser({ user: "appsmithuser", pwd: "${DBPASS}", roles: [{ role: "readWrite", db: "appsmith" }, { role: "dbAdmin", db: "appsmith" }] })
EOF
redis-cli -n 14 flushdb > /dev/null

rm -rf $D
mkdir -p $D/git
# The environment of docker.env (deploy/docker/fs/opt/appsmith/templates)
cat > $D/env << EOF
APPSMITH_DB_URL=mongodb://appsmithuser:${DBPASS}@127.0.0.1:27017/appsmith?replicaSet=rs0&authSource=appsmith
APPSMITH_REDIS_URL=redis://127.0.0.1:6379/14
# The RTS health check of the server (8091 by default: better-auth)
APPSMITH_RTS_PORT=8228
APPSMITH_ENCRYPTION_PASSWORD=$(pwgen -s 32 1)
APPSMITH_ENCRYPTION_SALT=$(pwgen -s 32 1)
APPSMITH_GIT_ROOT=${D}/git
APPSMITH_DISABLE_TELEMETRY=true
APPSMITH_DISABLE_INTERCOM=true
APPSMITH_INSTANCE_NAME=${CLOUDNAME}
APPSMITH_MAIL_ENABLED=true
APPSMITH_MAIL_HOST=127.0.0.1
APPSMITH_MAIL_PORT=25
APPSMITH_MAIL_SMTP_AUTH=false
APPSMITH_MAIL_SMTP_TLS_ENABLED=false
APPSMITH_MAIL_FROM=appsmith@${PRIMARY}
APPSMITH_REPLY_TO=admin@${PRIMARY}
APPSMITH_BASE_URL=https://appsmith.${PRIMARY}
# The docker.env of the image (the admin settings page writes it, a migration reads it): this file
APPSMITH_ENVFILE_PATH=${D}/env
EOF
chmod 600 $D/env
chown -R admin:admin $D

systemctl reset-failed $SERVICES 2> /dev/null
systemctl start $SERVICES
systemctl enable $SERVICES

# The admin: the first super user (setup page of a first start); no APPSMITH_ADMIN_EMAILS (it creates the account disabled at
# the start, before the setup) nor APPSMITH_SIGNUP_DISABLED (it refuses the setup). The health answers before the server takes
# the setup ("not ready", a redirect too): again until the redirect is the success page
for I in $(seq 120); do
	curl -sf -o /dev/null http://127.0.0.1:8227/api/v1/health && break
	sleep 2
done
for I in $(seq 30); do
	curl -s -o /dev/null -w "%{redirect_url}" -X POST -H "X-Requested-By: Appsmith" -H "Origin: https://appsmith.${PRIMARY}" --data-urlencode "name=Admin" \
		--data-urlencode "email=${EMAIL}" --data-urlencode "password=${PASSWD}" --data-urlencode "allowCollectingAnonymousData=false" \
		--data-urlencode "signupForNewsletter=false" http://127.0.0.1:8227/api/v1/users/super > $D/setup.log
	grep -q "signup-success" $D/setup.log && break
	sleep 5
done
grep -q "signup-success" $D/setup.log || echo "appsmith: setup failed, see $D/setup.log"

echo "{\"email\":\"${EMAIL}\", \"password\":\"${PASSWD}\", \"dbname\":\"appsmith\", \"dbuser\":\"appsmithuser\", \"dbpass\":\"${DBPASS}\"}" > /disk/admin/modules/_config_/appsmith.json
chown admin:admin /disk/admin/modules/_config_/appsmith.json

# The page of the app is static (Apache serves the editor): a hibernated server would only give a blank page (its API calls
# get the 503 that wakes it, the page doesn't retry). /_wake.php (the homepage) shows the starting page of the wake chain until
# the server answers, then goes to /
cat > $D/wake.php << 'PHPEOF'
<?php
header("Cache-Control: no-store");
$ch = curl_init("http://127.0.0.1:8227/api/v1/health");
curl_setopt_array($ch, [CURLOPT_RETURNTRANSFER => true, CURLOPT_TIMEOUT => 3]);
curl_exec($ch);
if (curl_getinfo($ch, CURLINFO_RESPONSE_CODE) != 200) {
	$_GET["m"] = "appsmith";
	$_SERVER["REDIRECT_STATUS"] = "503";
	include "/usr/local/modules/apache2/pages/starting.php";
	exit;
}
header("Location: /");
PHPEOF
cat > $D/apache2.conf << APACHEEOF
Alias /_wake.php $D/wake.php
<Directory $D>
	<Files wake.php>
		# The permission of the json (user): not a wake for anyone
		Require AppModulePermission user
	</Files>
</Directory>
APACHEEOF
chown root:root $D/wake.php $D/apache2.conf
chmod 644 $D/wake.php $D/apache2.conf

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
