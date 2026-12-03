#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# As Dockerfile.base of the project: yarn 4 build, then the production dependencies only; what the runner image copies goes to $DIR
FILE=outline-${VERSION}.tar.gz
cd /home/ai/build
WGET https://github.com/outline/outline/archive/refs/tags/${VERSION}.tar.gz $FILE
rm -rf /home/ai/build/$MODULE
mkdir /home/ai/build/$MODULE
tar -xzf $FILE -C /home/ai/build/$MODULE --strip-components=1
cd /home/ai/build/$MODULE
# Only listen on 127.0.0.1
sed -i 's|^  server.listen(normalizedPort);|  server.listen(normalizedPort, "127.0.0.1");|' server/main.ts
grep -q 'server.listen(normalizedPort, "127.0.0.1")' server/main.ts || exit 1
corepack enable
export NODE_OPTIONS=--max-old-space-size=6144
yarn install --immutable || exit 1
yarn build || exit 1
yarn workspaces focus --production || exit 1
rm -rf $DIR
mkdir -p $DIR
cp -a build server public .sequelizerc node_modules package.json $DIR/
