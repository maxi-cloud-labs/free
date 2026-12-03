#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

FILE=outerbasestudio-${VERSION}.tar.gz
cd /home/ai/build
WGET https://github.com/outerbase/studio/archive/${VERSION}.tar.gz $FILE
# Built in /home/ai/build/$MODULE, then the Next.js standalone output is copied to $DIR
rm -rf /home/ai/build/$MODULE
mkdir /home/ai/build/$MODULE
tar -xzf $FILE -C /home/ai/build/$MODULE --strip-components=1
cd /home/ai/build/$MODULE
# @opennextjs/cloudflare (cloudflare worker build only) depends on a pkg.pr.new tarball which is gone
jq 'del(.devDependencies["@opennextjs/cloudflare"]) | del(.dependencies["@opennextjs/cloudflare"])' package.json > package.json.new && mv package.json.new package.json
rm -f open-next.config.ts
npm install
NEXT_TELEMETRY_DISABLED=1 npm run build || exit 1
rm -rf $DIR
cp -a .next/standalone $DIR
cp -a public $DIR/
cp -a .next/static $DIR/.next/
