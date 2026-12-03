#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# As karakeep-linux.sh of the project: web + workers, sqlite in DATA_DIR, meilisearch of the meilisearch module
FILE=karakeep-${VERSION}.tar.gz
cd /home/ai/build
WGET https://github.com/karakeep-app/karakeep/archive/refs/tags/${VERSION}.tar.gz $FILE
# Built in /home/ai/build/$MODULE, then copied to $DIR
rm -rf /home/ai/build/$MODULE
mkdir /home/ai/build/$MODULE
tar -xzf $FILE -C /home/ai/build/$MODULE --strip-components=1
export NEXT_TELEMETRY_DISABLED=1
export PLAYWRIGHT_SKIP_BROWSER_DOWNLOAD=true
export CI=true
# pnpm 10 skips the build scripts not listed: better-sqlite3 and the other native modules need theirs
echo "dangerouslyAllowAllBuilds: true" >> /home/ai/build/$MODULE/pnpm-workspace.yaml
for APP in web workers cli; do
	cd /home/ai/build/$MODULE/apps/$APP
	pnpm i --frozen-lockfile
	pnpm build
done
rm -rf $DIR
rsync -a --exclude .git /home/ai/build/$MODULE/ $DIR/
