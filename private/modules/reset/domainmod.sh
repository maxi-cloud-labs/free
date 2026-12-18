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
\$secret_key = '$(openssl rand -hex 32)';
EOF

# The installer runs on PHP's built-in server: during a setup, the module's Apache vhost serves nothing until its setup is
# done (apache2.ts), so its localPort can't reach the installer (setup2 2026-12-16: 8 tries, all on the redirect page)
PORT=8249
sudo -u www-data php -S 127.0.0.1:$PORT -t /usr/local/modules/domainmod > /dev/null 2>&1 &
PHPPID=$!
for I in $(seq 1 20); do
	curl -s -o /dev/null "http://127.0.0.1:$PORT/install/language/" && break
	sleep 0.5
done

# The installer checks a csrf_token on each POST: read it from the step page, then post it (ready redirects to go.php which installs)
COOKIE_JAR=$(mktemp)
installStep() {
	STEP=$1
	shift
	TOKEN=$(curl -sS -b "$COOKIE_JAR" -c "$COOKIE_JAR" "http://127.0.0.1:$PORT/install/$STEP/" | sed -n 's/.*name="csrf_token" value="\([^"]*\)".*/\1/p' | head -n 1)
	curl -sS -L -o /dev/null -b "$COOKIE_JAR" -c "$COOKIE_JAR" "http://127.0.0.1:$PORT/install/$STEP/" --data-urlencode "csrf_token=$TOKEN" "$@"
}
installStep language -d new_language=en_US.UTF-8
installStep currency -d new_currency=USD
installStep timezone -d new_timezone=America/Los_Angeles
installStep administrator -d new_admin_first_name=Admin -d new_admin_last_name=Admin -d new_admin_username=admin --data-urlencode "new_admin_email=$EMAIL" --data-urlencode "new_admin_password=$PASSWD" --data-urlencode "new_admin_password_confirmation=$PASSWD"
installStep email-system --data-urlencode "new_system_email=$EMAIL"
installStep ready
kill $PHPPID
rm -f "$COOKIE_JAR"
N=$(mysql --defaults-file=/disk/admin/modules/mysql/conf.txt -N -e "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema='domainmodDB'")
[ "${N:-0}" -gt 0 ] || echo "domainmod: install failed"

echo "{\"email\":\"${EMAIL}\", \"username\":\"admin\", \"password\":\"${PASSWD}\", \"dbname\":\"${dbname}\", \"dbuser\":\"${dbuser}\", \"dbpass\":\"${DBPASSM}\"}" > /disk/admin/modules/_config_/domainmod.json
chown admin:admin /disk/admin/modules/_config_/domainmod.json

chown -R admin:admin /disk/admin/modules/domainmod

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
