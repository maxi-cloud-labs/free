#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

FILE=pingvinshare-${VERSION}.tar.gz
cd /home/ai/build
WGET https://github.com/stonith404/pingvin-share/archive/refs/tags/${VERSION}.tar.gz $FILE
rm -rf /home/ai/build/pingvinshare $DIR
mkdir -p /home/ai/build/pingvinshare $DIR/frontend $DIR/backend
tar -xzf $FILE -C /home/ai/build/pingvinshare --strip-components=1
cd /home/ai/build/pingvinshare/frontend
npm ci
NEXT_TELEMETRY_DISABLED=1 npm run build
cp -a public $DIR/frontend/
cp -a .next/standalone/. $DIR/frontend/
cp -a .next/static $DIR/frontend/.next/
cd ../backend
# Only listen on 127.0.0.1
sed -i -e 's|parseInt(process.env.BACKEND_PORT \|\| process.env.PORT \|\| "8080"),|parseInt(process.env.BACKEND_PORT \|\| process.env.PORT \|\| "8080"), "127.0.0.1",|' src/main.ts
npm ci
npx prisma generate
npm run build
RET=$?
if [ $RET = 0 ]; then
	echo "**CLEANING**"
	# No prune: the prisma CLI (devDependency) migrates the database at each start
	cp -a node_modules dist prisma package.json tsconfig.json $DIR/backend/
	cd /home/ai/build
	rm -rf /home/ai/build/pingvinshare
fi
