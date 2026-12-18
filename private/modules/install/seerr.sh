#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# As the Dockerfile of the project, natively: pnpm build (next + server), then the production dependencies only
FILE=seerr-${VERSION}.tar.gz
cd /home/ai/build
WGET https://github.com/seerr-team/seerr/archive/refs/tags/${VERSION}.tar.gz $FILE
rm -rf /home/ai/build/$MODULE
mkdir /home/ai/build/$MODULE
tar -xzf $FILE -C /home/ai/build/$MODULE --strip-components=1
cd /home/ai/build/$MODULE
# engines node ^22 with engine-strict: the node 24 of the image
sed -i "/^engine-strict/d" .npmrc
P=/home/ai/build/cache/pnpm-10.24.0
[ -x $P/node_modules/.bin/pnpm ] || (cd /home/ai/build && npm install --prefix $P --no-save pnpm@10.24.0) || exit 1
CI=true CYPRESS_INSTALL_BINARY=0 $P/node_modules/.bin/pnpm install --frozen-lockfile || exit 1
NODE_OPTIONS=--max-old-space-size=4096 COMMIT_TAG=$VERSION $P/node_modules/.bin/pnpm build || exit 1
[ -f dist/index.js ] && [ -d .next ] || { echo "seerr: build output missing"; exit 1; }
rm -rf node_modules
CI=true $P/node_modules/.bin/pnpm install --prod --frozen-lockfile || exit 1
rm -rf .next/cache
rm -rf $DIR
mkdir -p $DIR
rsync -a --exclude .git --exclude /src --exclude /server --exclude /cypress --exclude /docs ./ $DIR/
# The server's version, as the Dockerfile: without it the server says "local", the client (built with COMMIT_TAG) differs and
# shows "Seerr Updated, reload" on every page
echo "{\"commitTag\": \"$VERSION\"}" > $DIR/committag.json
cd /home/ai/build
rm -rf /home/ai/build/$MODULE $FILE
