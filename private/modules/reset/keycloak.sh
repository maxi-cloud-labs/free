#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset keycloak##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
DBPASSM=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/" 12 1)
PASSWD=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/" 12 1)

systemctl stop keycloak.service
mysql --defaults-file=/disk/admin/modules/mysql/conf.txt << EOF
DROP DATABASE IF EXISTS keycloakDB;
CREATE DATABASE keycloakDB CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
DROP USER IF EXISTS 'keycloakUser'@'localhost';
CREATE USER 'keycloakUser'@'localhost' IDENTIFIED BY '${DBPASSM}';
GRANT ALL PRIVILEGES ON keycloakDB.* TO 'keycloakUser'@'localhost';
FLUSH PRIVILEGES;
EOF

rm -rf /disk/admin/modules/keycloak
mkdir -p /disk/admin/modules/keycloak/data
cp -a /usr/local/modules/keycloak/conf.bak /disk/admin/modules/keycloak/conf
cat > /disk/admin/modules/keycloak/conf/keycloak.conf << EOF
db=mysql
db-url=jdbc:mysql://localhost:3306/keycloakDB
db-username=keycloakUser
db-password=${DBPASSM}
http-enabled=true
http-host=127.0.0.1
http-port=8146
hostname=https://keycloak.${CLOUDNAME}.maxi.cloud
proxy-headers=xforwarded
cache=local
EOF
# The bootstrap admin is only created at the first start, when the database is empty
cat > /disk/admin/modules/keycloak/env << EOF
KC_BOOTSTRAP_ADMIN_USERNAME=${CLOUDNAME}
KC_BOOTSTRAP_ADMIN_PASSWORD=${PASSWD}
JAVA_OPTS_KC_HEAP=-XX:MaxRAMPercentage=10
EOF
chmod 600 /disk/admin/modules/keycloak/env /disk/admin/modules/keycloak/conf/keycloak.conf
echo "{\"username\":\"${CLOUDNAME}\", \"password\":\"${PASSWD}\", \"dbname\":\"keycloakDB\", \"dbuser\":\"keycloakUser\", \"dbpass\":\"${DBPASSM}\"}" > /disk/admin/modules/_config_/keycloak.json
chown admin:admin /disk/admin/modules/_config_/keycloak.json
chown -R admin:admin /disk/admin/modules/keycloak
systemctl start keycloak.service
systemctl enable keycloak.service
# The first start creates the tables and the bootstrap admin (minutes on a Pi): the reset waits for it, a stop in the
# middle (idle suspend) leaves a half-migrated database
for I in $(seq 200); do
	curl -s -o /dev/null -f http://127.0.0.1:8146/realms/master && break
	sleep 3
done
[ $I = 200 ] && echo "keycloak: first start failed"

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
