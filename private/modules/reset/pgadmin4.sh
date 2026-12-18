#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset pgadmin4##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
EMAIL="admin@${CLOUDNAME}.maxi.cloud"
PASSWD=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/" 12 1)

systemctl stop pgadmin4.service
rm -rf /disk/admin/modules/pgadmin4
mkdir -p /disk/admin/modules/pgadmin4/sessions /disk/admin/modules/pgadmin4/storage
chown -R admin:admin /disk/admin/modules/pgadmin4
cd /usr/local/modules/pgadmin4/app
su admin -c "PGADMIN_SETUP_EMAIL='${EMAIL}' PGADMIN_SETUP_PASSWORD='${PASSWD}' /usr/local/modules/pgadmin4/bin/python setup.py setup-db" > /tmp/reset-pgadmin4-$(date +%s).log 2>&1
# The PostgreSQL of the board, registered for the admin with its postgres password in a pgpass of the admin's storage directory
# (PassFile is relative to it in server mode, libpq wants it 0600)
PGUSER_=$(jq -r ".username // \"postgres\"" /disk/admin/modules/_config_/postgresql.json 2> /dev/null)
PGPASS_=$(jq -r ".password // empty" /disk/admin/modules/_config_/postgresql.json 2> /dev/null)
if [ -n "$PGPASS_" ]; then
	S=/disk/admin/modules/pgadmin4/storage/$(echo "$EMAIL" | tr "@" "_")
	mkdir -p "$S"
	printf "127.0.0.1:5432:*:%s:%s\n" "$PGUSER_" "$(printf "%s" "$PGPASS_" | sed 's/\\/\\\\/g; s/:/\\:/g')" > "$S/pgpass"
	chmod 600 "$S/pgpass"
	cat > /tmp/pgadmin4-servers.json << EOF
{"Servers": {"1": {"Name": "PostgreSQL (${CLOUDNAME})", "Group": "Servers", "Host": "127.0.0.1", "Port": 5432,
"MaintenanceDB": "postgres", "Username": "${PGUSER_}", "SSLMode": "prefer", "PassFile": "/pgpass"}}}
EOF
	chown -R admin:admin /disk/admin/modules/pgadmin4/storage /tmp/pgadmin4-servers.json
	su admin -c "/usr/local/modules/pgadmin4/bin/python setup.py load-servers /tmp/pgadmin4-servers.json --user '${EMAIL}'" > /dev/null 2>&1 || echo "pgadmin4: server registration failed"
	rm -f /tmp/pgadmin4-servers.json
fi
echo "{\"email\":\"${EMAIL}\", \"password\":\"${PASSWD}\"}" > /disk/admin/modules/_config_/pgadmin4.json
chown admin:admin /disk/admin/modules/_config_/pgadmin4.json
systemctl start pgadmin4.service
systemctl enable pgadmin4.service

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
