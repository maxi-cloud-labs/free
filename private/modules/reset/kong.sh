#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset kong##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
DBPASSP=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/," 12 1)
D=/disk/admin/modules/kong
systemctl stop kong.service
rm -rf $D
mkdir -p $D/prefix

export PGPASSWORD=$(jq -r .password /disk/admin/modules/_config_/postgresql.json)
su postgres -c "psql" << EOF
DROP DATABASE IF EXISTS kongdb;
DROP USER IF EXISTS konguser;
CREATE USER konguser WITH ENCRYPTED PASSWORD '${DBPASSP}';
CREATE DATABASE kongdb OWNER konguser;
\q
EOF
unset PGPASSWORD

# Gateway (proxy) on 127.0.0.1:8248 for the apps of the board, Admin API on 8250 (Apache2: /api/) and Kong Manager on 8251
# (Apache2: /), no TLS listeners nor status API. Kong Manager OSS has no login: the module is admin-only, never public.
# One worker for the RAM of the board. nginx_user nobody: no "user" directive (nginx runs as admin, not root)
cat > $D/kong.conf << EOF
prefix = $D/prefix
database = postgres
pg_host = 127.0.0.1
pg_port = 5432
pg_user = konguser
pg_password = ${DBPASSP}
pg_database = kongdb
proxy_listen = 127.0.0.1:8248
admin_listen = 127.0.0.1:8250
admin_gui_listen = 127.0.0.1:8251
admin_gui_api_url = https://kong.${CLOUDNAME}.maxi.cloud/api
status_listen = off
nginx_user = nobody
nginx_worker_processes = 1
anonymous_reports = off
EOF
chmod 600 $D/kong.conf
chown -R admin:admin $D

su admin -s /bin/sh -c "/usr/local/bin/kong migrations bootstrap -c $D/kong.conf" || echo "kong: migrations failed"

echo "{\"gateway\":\"http://127.0.0.1:8248\", \"dbname\":\"kongdb\", \"dbuser\":\"konguser\", \"dbpass\":\"${DBPASSP}\"}" > /disk/admin/modules/_config_/kong.json
chown admin:admin /disk/admin/modules/_config_/kong.json
chmod 600 /disk/admin/modules/_config_/kong.json

systemctl reset-failed kong.service 2> /dev/null
systemctl start kong.service
systemctl enable kong.service
for I in $(seq 30); do
	[ "$(curl -s -o /dev/null -w "%{http_code}" http://127.0.0.1:8251/)" = "200" ] && break
	[ $I -eq 30 ] && echo "kong: no answer of Kong Manager on 8251"
	sleep 1
done

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
