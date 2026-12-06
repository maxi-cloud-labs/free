#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset sharry##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
DBPASSP=$(pwgen -s 16 1)
PASSWD=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/" 12 1)
SECRET=$(tr -dc 'a-f0-9' < /dev/urandom | head -c 64)

systemctl stop sharry.service
# PostgreSQL: the flyway scripts of sharry for mysql use MariaDB syntax (DROP COLUMN IF EXISTS) that MySQL 8 rejects
# The password of postgres (md5 for local connections once the postgresql module is set up)
export PGPASSWORD=$(jq -r ".password // empty" /disk/admin/modules/_config_/postgresql.json 2> /dev/null)
su postgres -c "psql" << EOF
DROP DATABASE IF EXISTS sharrydb;
DROP USER IF EXISTS sharryuser;
CREATE USER sharryuser WITH ENCRYPTED PASSWORD '${DBPASSP}';
CREATE DATABASE sharrydb OWNER sharryuser;
\q
EOF

rm -rf /disk/admin/modules/sharry
mkdir -p /disk/admin/modules/sharry
# Merged with the reference configuration of Sharry: only what differs
cat > /disk/admin/modules/sharry/sharry.conf << EOF
sharry.restserver {
  base-url = "https://sharry.${CLOUDNAME}.maxi.cloud"
  bind {
    address = "127.0.0.1"
    port = 8149
  }
  backend {
    auth {
      server-secret = "hex:${SECRET}"
      fixed {
        enabled = true
        user = "${CLOUDNAME}"
        password = "${PASSWD}"
      }
    }
    jdbc {
      url = "jdbc:postgresql://127.0.0.1:5432/sharrydb"
      user = "sharryuser"
      password = "${DBPASSP}"
    }
    signup {
      mode = "closed"
    }
  }
}
EOF
chmod 600 /disk/admin/modules/sharry/sharry.conf
echo "{\"username\":\"${CLOUDNAME}\", \"password\":\"${PASSWD}\", \"dbname\":\"sharrydb\", \"dbuser\":\"sharryuser\", \"dbpass\":\"${DBPASSP}\"}" > /disk/admin/modules/_config_/sharry.json
chown admin:admin /disk/admin/modules/_config_/sharry.json
chown -R admin:admin /disk/admin/modules/sharry
systemctl start sharry.service
systemctl enable sharry.service

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
