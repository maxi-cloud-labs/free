#!/bin/sh

helper() {
echo "*******************************************************"
echo "Usage for run [-b -c -d -h -i]"
echo "b:	Build on PC"
echo "c:	Clean on PC"
echo "d:	Light clean on PC"
echo "h:	Print this usage and exit"
echo "i:	Install during install"
exit 0
}

BUILD=0
CLEAN=0
INSTALL=0
while getopts bcdhi opt; do
	case "$opt" in
		b) BUILD=1;;
		c) CLEAN=1;;
		d) CLEAN=2;;
		h) helper;;
		i) INSTALL=1;;
	esac
done

cd `dirname $0`
if [ $INSTALL = 1 ]; then
	#During install only
	echo "{}" > /disk/admin/modules/_config_/_core_.json
	echo "{}" > /disk/admin/modules/_config_/_modules_.json
	rm -rf betterauth /disk/admin/modules/betterauth
	mkdir /disk/admin/modules/betterauth/
	npm install --dangerously-allow-all-scripts
	sed -i -e 's/PRODUCTION=false/PRODUCTION=true/' .env
	npx auth migrate -y
	rm -f /disk/admin/modules/betterauth/secret.txt
	chown -R admin:admin /disk/admin/modules/betterauth
	npm run build
	rm -rf /usr/local/modules/betterauth
	cp -a betterauth /usr/local/modules
	cp -a node_modules /usr/local/modules/betterauth
elif [ $BUILD = 1 ]; then
	#On PC only
	npm install --dangerously-allow-all-scripts
	ENVOLD=`cat .env`
	sed -i -e 's/PRODUCTION=false/PRODUCTION=true/' .env
	npm run build
	echo $ENVOLD > .env
elif [ $CLEAN = 1 ]; then
	#On PC only
	echo "{}" > ../rootfs/disk/admin/modules/_config_/_core_.json
	echo "{}" > ../rootfs/disk/admin/modules/_config_/_modules_.json
	rm -rf node_modules betterauth ../rootfs/disk/admin/modules/apache2 ../rootfs/disk/admin/modules/betterauth ../rootfs/disk/admin/modules/frp
elif [ $CLEAN = 2 ]; then
	#On PC only
	echo "{}" > ../rootfs/disk/admin/modules/_config_/_core_.json
	echo "{}" > ../rootfs/disk/admin/modules/_config_/_modules_.json
	rm -rf betterauth ../rootfs/disk/admin/modules/betterauth
	./prepare.sh
else
	#On PC only
	echo "export const VERSION = '`cat ../rootfs/usr/local/modules/_core_/version.txt`';" > ../client/src/app/version.ts
	if [ ! -d node_modules ]; then
		npm install
	fi
	if [ ! -d ../rootfs/disk/admin/modules/betterauth/ ]; then
		DATA=$(cat << EOF
{
	"ai": {
		"keys": {
			"_server_": "fake_key"
		},
		"routingModules": {
			"_all_": "_server_"
		},
		"routingPerModule": false
	},
	"hardware": {
		"disk": "/dev/nvme0n1p2",
		"dongle": {
			"noBuzzer": 0,
			"rotation": 0,
			"sleepKeepLed": 0
		},
		"mem": "31",
		"model": "PC",
		"serial": "1234567890abcdef",
		"timezone": "America/Los_Angeles"
	},
	"info": {
		"domain": "example.com",
		"language": "en",
		"name": "demo",
		"setup": "done2",
		"shortname": "mc"
	},
	"ipLocal": "",
	"ipExtern": "",
	"security": {
		"adminSudo": true,
		"includeTorrent": true,
		"grantLocalPermission": true,
		"newUserNeedsApproval": true,
		"signInNotification": false,
		"updateRemoteIP": true
	}
}
EOF
)
		echo $DATA | jq . > ../rootfs/disk/admin/modules/_config_/_core_.json
		mkdir -p ../rootfs/disk/admin/modules/betterauth
		npx auth migrate -y
		# Wait for the dev server to listen before creating the demo user
		(curl -s -o /dev/null --retry 60 --retry-delay 1 --retry-connrefused http://localhost:8091/auth/status && ./test.sh -c) &
	fi
	npm run dev
fi
