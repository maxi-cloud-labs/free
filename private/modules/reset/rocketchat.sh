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
	mongosh --quiet --host 127.0.0.1 -u admin -p "$MONGOPASS" --authenticationDatabase admin --eval "rs.status().myState" 2> /dev/null | grep -q "^1$" && break
	sleep 1
done
mongosh --quiet --host 127.0.0.1 -u admin -p "$MONGOPASS" --authenticationDatabase admin > /dev/null << EOF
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
EOF
chmod 600 $D/env
chown -R admin:admin $D
echo "{\"username\":\"${CLOUDNAME}\", \"email\":\"${EMAIL}\", \"password\":\"${PASSWD}\", \"dbname\":\"rocketchat\", \"dbuser\":\"rocketchatuser\", \"dbpass\":\"${DBPASS}\"}" > /disk/admin/modules/_config_/rocketchat.json
chown admin:admin /disk/admin/modules/_config_/rocketchat.json
systemctl reset-failed rocketchat.service 2> /dev/null
systemctl start rocketchat.service
systemctl enable rocketchat.service

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
