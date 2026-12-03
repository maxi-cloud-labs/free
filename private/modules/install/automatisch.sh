#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# As docker/Dockerfile: the web build, then the backend with its production dependencies
FILE=automatisch-${VERSION}.tar.gz
cd /home/ai/build
WGET https://github.com/automatisch/automatisch/archive/refs/tags/${VERSION}.tar.gz $FILE
rm -rf /home/ai/build/$MODULE
mkdir /home/ai/build/$MODULE
tar -xzf $FILE -C /home/ai/build/$MODULE --strip-components=1
cd /home/ai/build/$MODULE/packages/web
yarn
yarn build || exit 1
cd ../backend
# Listen on localhost only (Apache in front)
sed -i 's/app.listen(appConfig.port, /app.listen(appConfig.port, "127.0.0.1", /' src/server.js
# isolated-vm 5 doesn't build with node 24 (v8 API): 6.x
jq '.dependencies["isolated-vm"] = "^6.2.0"' package.json > package.json.new && mv package.json.new package.json
yarn --production || exit 1
rm -rf $DIR
mkdir -p $DIR/packages/web
cp -a /home/ai/build/$MODULE/packages/web/build $DIR/packages/web/
rsync -a --exclude /test ./ $DIR/packages/backend/
# Winston writes logs/ in the working directory
ln -sfn /disk/admin/modules/automatisch/logs $DIR/packages/backend/logs
