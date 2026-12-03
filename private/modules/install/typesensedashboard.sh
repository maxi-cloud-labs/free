#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cd /home/ai/build/cache/clone/typesensedashboard
npm install
# Electron sources aren't built for the SPA and fail the vue-tsc check
rm -rf src-electron
./node_modules/.bin/quasar prepare
PUBLIC_PATH=./ ./node_modules/.bin/quasar build
RET=$?
if [ $RET = 0 ]; then
	echo "**CLEANING**"
	rm -rf $DIR
	cp -a dist/spa $DIR
	ln -sf /disk/admin/modules/typesensedashboard/config.json $DIR/
fi
