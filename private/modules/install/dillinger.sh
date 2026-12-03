#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cd /home/ai/build/cache/clone/dillinger
npm ci
sync
echo 3 > /proc/sys/vm/drop_caches
NEXT_TELEMETRY_DISABLED=1 npm run build
RET=$?
if [ $RET = 0 ]; then
	echo "**CLEANING**"
	npm prune --omit=dev
	rm -rf .next/cache
fi
rm -rf $DIR
mkdir -p $DIR
rsync -a --exclude .git --exclude tests ./ $DIR/
cd $DIR
