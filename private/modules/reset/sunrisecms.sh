#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset sunrisecms##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
PASSWD=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/" 12 1)
SECRET=$(tr -dc 'a-f0-9' < /dev/urandom | head -c 64)

systemctl stop sunrisecms.service
rm -rf /disk/admin/modules/sunrisecms
mkdir -p /disk/admin/modules/sunrisecms/backups /disk/admin/modules/sunrisecms/sessions
# One administrator, checked by a function authenticator; the database is created at the first start
cat > /disk/admin/modules/sunrisecms/config.js << EOF
import { config as cemeteryConfig } from '/usr/local/modules/sunrisecms/data/partialConfigs/partialConfig.js'

export const config = { ...cemeteryConfig }
config.application = { ...config.application, httpPort: 8169, maximumProcesses: 1 }
config.session = { ...config.session, secret: '${SECRET}' }
config.login = {
	authentication: {
		type: 'function',
		config: {
			// Called with "<domain>\\<userName>" (the domain is empty here): compare after the backslash (char 92)
			authenticate: (userName, password) => userName.split(String.fromCharCode(92)).pop() === '${CLOUDNAME}' && password === '${PASSWD}'
		}
	},
	domain: ''
}
config.users = {
	canLogin: ['${CLOUDNAME}'],
	canUpdate: ['${CLOUDNAME}'],
	canUpdateWorkOrders: ['${CLOUDNAME}'],
	isAdmin: ['${CLOUDNAME}']
}

export default config
EOF
chmod 600 /disk/admin/modules/sunrisecms/config.js
echo "{\"username\":\"${CLOUDNAME}\", \"password\":\"${PASSWD}\"}" > /disk/admin/modules/_config_/sunrisecms.json
chown admin:admin /disk/admin/modules/_config_/sunrisecms.json
chown -R admin:admin /disk/admin/modules/sunrisecms
systemctl start sunrisecms.service
systemctl enable sunrisecms.service

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
