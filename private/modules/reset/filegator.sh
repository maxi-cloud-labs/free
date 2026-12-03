#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset filegator##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
PASSWD=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/" 12 1)

rm -rf /disk/admin/modules/filegator
mkdir -p /disk/admin/modules/filegator/repository /disk/admin/modules/filegator/private/logs /disk/admin/modules/filegator/private/tmp
cp /usr/local/modules/filegator/private.bak/.htaccess /disk/admin/modules/filegator/private/
# The admin user, the guest has no permission
HASH=$(php -r 'echo password_hash($argv[1], PASSWORD_BCRYPT);' "${PASSWD}")
jq -n --arg u "${CLOUDNAME}" --arg p "${HASH}" '{"1":{"username":$u,"name":$u,"role":"admin","homedir":"/","permissions":"read|write|upload|download|batchdownload|zip|chmod","password":$p},"2":{"username":"guest","name":"Guest","role":"guest","homedir":"/","permissions":"","password":""}}' > /disk/admin/modules/filegator/private/users.json
echo "{\"username\":\"${CLOUDNAME}\", \"password\":\"${PASSWD}\"}" > /disk/admin/modules/_config_/filegator.json
chown admin:admin /disk/admin/modules/_config_/filegator.json
chown -R www-data:admin /disk/admin/modules/filegator

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
