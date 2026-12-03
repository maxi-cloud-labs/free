#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset docuseal##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
PRIMARY="${CLOUDNAME}.maxi.cloud"
EMAIL="admin@${PRIMARY}"
PASSWD=$(pwgen -s 16 1)
D=/disk/admin/modules/docuseal
PORT=8178

# WORKDIR: sqlite database, attachments and docuseal.env (SECRET_KEY_BASE made at the first start); migrations run at start
systemctl stop docuseal.service
rm -rf $D
mkdir -p $D/tmp/cache $D/tmp/pids $D/log
chown -R admin:admin $D
systemctl start docuseal.service
systemctl enable docuseal.service

# The setup page (first user + account + app url), posted with its csrf token
COOKIE_JAR=$(mktemp)
for I in $(seq 120); do
	TOKEN=$(curl -s -m 5 -b "$COOKIE_JAR" -c "$COOKIE_JAR" http://127.0.0.1:${PORT}/setup | sed -n 's/.*name="authenticity_token" value="\([^"]*\)".*/\1/p' | head -n 1)
	[ -n "$TOKEN" ] && break
	sleep 2
done
curl -s -o /dev/null -w "setup %{http_code}\n" -b "$COOKIE_JAR" -c "$COOKIE_JAR" http://127.0.0.1:${PORT}/setup \
	--data-urlencode "authenticity_token=$TOKEN" \
	--data-urlencode "account[name]=${CLOUDNAME}" -d "account[timezone]=UTC" \
	-d "user[first_name]=Admin" --data-urlencode "user[last_name]=${CLOUDNAME}" \
	--data-urlencode "user[email]=${EMAIL}" --data-urlencode "user[password]=${PASSWD}" \
	--data-urlencode "encrypted_config[value]=https://docuseal.${PRIMARY}"
rm -f "$COOKIE_JAR"

echo "{\"email\":\"${EMAIL}\", \"password\":\"${PASSWD}\"}" > /disk/admin/modules/_config_/docuseal.json
chown admin:admin /disk/admin/modules/_config_/docuseal.json

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
