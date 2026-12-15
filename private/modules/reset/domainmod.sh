#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset domainmod##################"
DATE=$(date +%s)
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
EMAIL="admin@${CLOUDNAME}.maxi.cloud"
DBPASSM=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/" 12 1)
PASSWD=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/" 12 1)

mysql --defaults-file=/disk/admin/modules/mysql/conf.txt << EOF
DROP DATABASE IF EXISTS domainmodDB;
CREATE DATABASE domainmodDB;
DROP USER IF EXISTS 'domainmodUser'@'localhost';
CREATE USER 'domainmodUser'@'localhost' IDENTIFIED BY '${DBPASSM}';
GRANT ALL PRIVILEGES ON domainmodDB.* TO 'domainmodUser'@'localhost';
FLUSH PRIVILEGES;
EOF

rm -rf /disk/admin/modules/domainmod
mkdir /disk/admin/modules/domainmod

dbhost="localhost"
dbname="domainmodDB"
dbuser="domainmodUser"
cat > /disk/admin/modules/domainmod/config.inc.php << EOF
<?php
\$web_root = "";
\$dbhostname = '${dbhost}';
\$dbname = '${dbname}';
\$dbusername = '${dbuser}';
\$dbpassword = '${DBPASSM}';
EOF

# The installer checks a csrf_token on each POST: read it from the step page, then post it (ready redirects to go.php which installs)
COOKIE_JAR=$(mktemp)
PORT=$(jq -r .domainmod.localPort /usr/local/modules/_core_/web/assets/modulesdefault.json)
installStep() {
	STEP=$1
	shift
	TOKEN=$(curl -sS -b "$COOKIE_JAR" -c "$COOKIE_JAR" "http://localhost:$PORT/install/$STEP/" | sed -n 's/.*name="csrf_token" value="\([^"]*\)".*/\1/p' | head -n 1)
	curl -sS -L -o /dev/null -b "$COOKIE_JAR" -c "$COOKIE_JAR" "http://localhost:$PORT/install/$STEP/" --data-urlencode "csrf_token=$TOKEN" "$@"
}
# Through Apache (the web installer): checked by its tables and retried, Apache reloads many times during a setup (setup2
# 2026-12-14: 3 tries 10 s apart weren't enough, the installer was left at its first page)
for I in 1 2 3 4 5 6 7 8; do
	installStep language -d new_language=en_US.UTF-8
	installStep currency -d new_currency=USD
	installStep timezone -d new_timezone=America/Los_Angeles
	installStep administrator -d new_admin_first_name=Admin -d new_admin_last_name=Admin -d new_admin_username=admin --data-urlencode "new_admin_email=$EMAIL" --data-urlencode "new_admin_password=$PASSWD" --data-urlencode "new_admin_password_confirmation=$PASSWD"
	installStep email-system --data-urlencode "new_system_email=$EMAIL"
	installStep ready
	N=$(mysql --defaults-file=/disk/admin/modules/mysql/conf.txt -N -e "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema='domainmodDB'")
	[ "${N:-0}" -gt 0 ] && break
	[ $I = 8 ] && echo "domainmod: install failed"
	sleep 15
done
rm -f "$COOKIE_JAR"

echo "{\"email\":\"${EMAIL}\", \"username\":\"admin\", \"password\":\"${PASSWD}\", \"dbname\":\"${dbname}\", \"dbuser\":\"${dbuser}\", \"dbpass\":\"${DBPASSM}\"}" > /disk/admin/modules/_config_/domainmod.json
chown admin:admin /disk/admin/modules/_config_/domainmod.json

chown -R admin:admin /disk/admin/modules/domainmod

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
