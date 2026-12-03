#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

FILE=homepage-${VERSION}.tar.gz
cd /home/ai/build
WGET https://github.com/gethomepage/homepage/archive/refs/tags/${VERSION}.tar.gz $FILE
rm -rf /home/ai/build/homepage
mkdir /home/ai/build/homepage
tar -xzf $FILE -C /home/ai/build/homepage --strip-components=1
cd /home/ai/build/homepage
pnpm install --frozen-lockfile
NEXT_TELEMETRY_DISABLED=1 NEXT_PUBLIC_VERSION=$VERSION pnpm run build
RET=$?
if [ $RET = 0 ]; then
	echo "**CLEANING**"
	# Next.js standalone output only
	rm -rf $DIR
	cp -a .next/standalone $DIR
	cp -a public $DIR/
	cp -a .next/static $DIR/.next/
	cd /home/ai/build
	rm -rf /home/ai/build/homepage
	# config/ (yaml files) lives in /disk/admin/modules/homepage
	ln -sf /disk/admin/modules/homepage $DIR/config
fi
