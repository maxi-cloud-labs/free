#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset memos##################"
# Autologin: the sign in is binary protobuf (length before each string), so the replacements keep the placeholders lengths,
# 14 for _app_username_ and 29 for the password token
USERNAME=maxicloudadmin
PASSWD=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/" 29 1)

systemctl stop memos.service
rm -rf /disk/admin/modules/memos
mkdir -p /disk/admin/modules/memos/data /disk/admin/modules/memos/config
printf "%s" "${PASSWD}" > /disk/admin/modules/memos/password
chmod 600 /disk/admin/modules/memos/password
# Declarative configuration applied at startup: the admin user (password written only once) and no registration
cat > /disk/admin/modules/memos/config/instance.json << EOF
{
	"instanceSettings": [
		{ "name": "instance/settings/GENERAL", "generalSetting": { "disallowUserRegistration": true } }
	],
	"users": [
		{ "name": "users/${USERNAME}", "username": "${USERNAME}", "role": "ADMIN", "password": "\${file:/disk/admin/modules/memos/password}" }
	],
	"lifecycle": [
		{ "resource": "users/${USERNAME}", "preventDestroy": true, "writeOnlyVersion": 1 }
	]
}
EOF
echo "{\"username\":\"${USERNAME}\", \"password\":\"${PASSWD}\"}" > /disk/admin/modules/_config_/memos.json
chown admin:admin /disk/admin/modules/_config_/memos.json
chown -R admin:admin /disk/admin/modules/memos
systemctl start memos.service
systemctl enable memos.service

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
