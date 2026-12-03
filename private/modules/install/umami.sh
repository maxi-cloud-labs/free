#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

FILE=umami-${VERSION}.tar.gz
cd /home/ai/build
WGET https://github.com/umami-software/umami/archive/refs/tags/${VERSION}.tar.gz $FILE
# Built in /home/ai/build/$MODULE, then copied to $DIR
rm -rf /home/ai/build/$MODULE
mkdir /home/ai/build/$MODULE
tar -xzf $FILE -C /home/ai/build/$MODULE --strip-components=1
cd /home/ai/build/$MODULE
# engines pins an exact pnpm version
jq 'del(.engines)' package.json > package.json.new && mv package.json.new package.json
pnpm install --frozen-lockfile
# The build doesn't connect to the database (build:docker skips the checks)
DATABASE_URL=postgresql://build:build@localhost:5432/build NEXT_TELEMETRY_DISABLED=1 pnpm run build:docker
# Runtime dependencies only, no build cache
pnpm prune --prod
rm -rf .next/cache
rm -rf $DIR
rsync -a --exclude .git /home/ai/build/$MODULE/ $DIR/
