#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset invidious##################"
systemctl stop invidious-companion.service
systemctl stop invidious.service
SALT=$(tr -dc 'a-f0-9' < /dev/urandom | head -c 16)
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
PASSWD=$(pwgen -s 16 1)
DBPASSP=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/," 12 1)

export PGPASSWORD=`jq -r .password /disk/admin/modules/_config_/postgresql.json`
su postgres -c "psql" << EOF
DROP DATABASE IF EXISTS invidiousdb;
CREATE DATABASE invidiousdb;
DROP USER IF EXISTS invidioususer;
CREATE USER invidioususer WITH ENCRYPTED PASSWORD '${DBPASSP}';
GRANT ALL PRIVILEGES ON DATABASE invidiousdb TO invidioususer;
\c invidiousdb
GRANT ALL PRIVILEGES ON SCHEMA public TO invidioususer;
GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA public TO invidioususer;
GRANT CREATE ON SCHEMA public TO invidioususer;
\q
EOF
unset PGPASSWORD

rm -rf /disk/admin/modules/invidious
mkdir -p /disk/admin/modules/invidious/tmp /disk/admin/modules/invidious/companion/deno
cp /usr/local/modules/invidious/config/config.example.yml /disk/admin/modules/invidious/config.yml
sed -i -e "s/^  user:.*/  user: invidioususer/" /disk/admin/modules/invidious/config.yml
sed -i -e "s/^  password:.*/  password: ${DBPASSP}/" /disk/admin/modules/invidious/config.yml
sed -i -e "s/^  dbname:.*/  dbname: invidiousdb/" /disk/admin/modules/invidious/config.yml
sed -i -e "s/^hmac_key:.*/hmac_key: \"${SALT}\"/" /disk/admin/modules/invidious/config.yml
sed -i -e "s/^#invidious_companion:.*/invidious_companion:/" /disk/admin/modules/invidious/config.yml
sed -i -e 's@^#  \- private_url:.*@  - private_url: "http://localhost:8282/companion"@' /disk/admin/modules/invidious/config.yml
sed -i -e "s/^#invidious_companion_key:.*/invidious_companion_key: \"${SALT}\"/" /disk/admin/modules/invidious/config.yml
sed -i -e "s/^#host_binding:.*/host_binding: 127.0.0.1/" /disk/admin/modules/invidious/config.yml
sed -i -e "s/^  #default_home:.*/  default_home: Trending/" /disk/admin/modules/invidious/config.yml
# The account is registered by the login form (no captcha meanwhile), then registration is closed
sed -i -e "s/^#captcha_enabled:.*/captcha_enabled: false/" /disk/admin/modules/invidious/config.yml
sed -i -e "s/^#registration_enabled:.*/registration_enabled: true/" /disk/admin/modules/invidious/config.yml
cd /usr/local/modules/invidious
./invidious --migrate

echo "{\"username\":\"${CLOUDNAME}\", \"password\":\"${PASSWD}\", \"dbname\":\"invidiousdb\", \"dbuser\":\"invidioususer\", \"dbpass\":\"${DBPASSP}\"}" > /disk/admin/modules/_config_/invidious.json
echo "SERVER_SECRET_KEY=${SALT}" > /disk/admin/modules/invidious/companion.env
chown admin:admin /disk/admin/modules/_config_/invidious.json
chown -R admin:admin /disk/admin/modules/invidious
systemctl start invidious-companion.service
systemctl start invidious.service
systemctl enable invidious-companion.service
systemctl enable invidious.service
for I in $(seq 60); do
	curl -sf -o /dev/null http://127.0.0.1:3000/login && break
	sleep 2
done
curl -s -o /dev/null --data-urlencode "email=${CLOUDNAME}" --data-urlencode "password=${PASSWD}" -d "action=signin" "http://127.0.0.1:3000/login?type=invidious"
[ "$(PGPASSWORD=$(jq -r .password /disk/admin/modules/_config_/postgresql.json) su postgres -c "psql -tA invidiousdb -c \"SELECT count(*) FROM users WHERE email = '${CLOUDNAME}'\"")" = "1" ] || echo "invidious: account creation failed"
sed -i -e "s/^registration_enabled:.*/registration_enabled: false/" /disk/admin/modules/invidious/config.yml
systemctl restart invidious.service

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
