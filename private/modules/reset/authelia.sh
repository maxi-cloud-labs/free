#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset authelia##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
PRIMARY="${CLOUDNAME}.maxi.cloud"
EMAIL="admin@${PRIMARY}"
PASSWD=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/" 12 1)
JWT=$(tr -dc 'a-f0-9' < /dev/urandom | head -c 64)
SESSION=$(tr -dc 'a-f0-9' < /dev/urandom | head -c 64)
STORAGE=$(tr -dc 'a-f0-9' < /dev/urandom | head -c 64)

systemctl stop authelia.service
rm -rf /disk/admin/modules/authelia
mkdir -p /disk/admin/modules/authelia
cat > /disk/admin/modules/authelia/configuration.yml << EOF
server:
  address: "tcp://127.0.0.1:8139/"
log:
  level: info
theme: auto
identity_validation:
  reset_password:
    jwt_secret: "${JWT}"
authentication_backend:
  file:
    path: /disk/admin/modules/authelia/users.yml
access_control:
  default_policy: one_factor
session:
  secret: "${SESSION}"
  cookies:
    - domain: "${PRIMARY}"
      authelia_url: "https://authelia.${PRIMARY}"
storage:
  encryption_key: "${STORAGE}"
  local:
    path: /disk/admin/modules/authelia/db.sqlite3
notifier:
  filesystem:
    filename: /disk/admin/modules/authelia/notification.txt
EOF
HASH=$(/usr/bin/authelia crypto hash generate argon2 --password "${PASSWD}" | sed -n 's/^Digest: //p')
cat > /disk/admin/modules/authelia/users.yml << EOF
users:
  ${CLOUDNAME}:
    disabled: false
    displayname: "${CLOUDNAME}"
    password: "${HASH}"
    email: "${EMAIL}"
    groups:
      - admins
EOF
chmod 600 /disk/admin/modules/authelia/configuration.yml /disk/admin/modules/authelia/users.yml
echo "{\"email\":\"${EMAIL}\", \"username\":\"${CLOUDNAME}\", \"password\":\"${PASSWD}\"}" > /disk/admin/modules/_config_/authelia.json
chown admin:admin /disk/admin/modules/_config_/authelia.json
chown -R admin:admin /disk/admin/modules/authelia
systemctl start authelia.service
systemctl enable authelia.service

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
