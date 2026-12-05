#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# As the Dockerfile of the project without its supervisord/caddy (Apache2 serves the editor, proxies /api to the server, /rts
# to the rts): server (spring, mvn of app/server/build.sh, JDK 25 of apt) in $DIR/server, editor (client build) in $DIR/editor,
# rts and mcp (node) in $DIR/rts and $DIR/mcp, the scripts of the image (run-java.sh: JVM options) in $DIR/opt.
# MongoDB only (the mongodb module, replica set required), Redis. PostgreSQL support was removed upstream.
apt-get -y install openjdk-25-jdk-headless maven redis-server
FILE=appsmith-${VERSION}.tar.gz
B=/home/ai/build/$MODULE
cd /home/ai/build
WGET https://github.com/appsmithorg/appsmith/archive/refs/tags/${VERSION}.tar.gz $FILE
rm -rf $B
mkdir $B
tar -xzf $FILE -C $B --strip-components=1
export JAVA_HOME=/usr/lib/jvm/java-25-openjdk-arm64 MAVEN_OPTS="-Dmaven.repo.local=/home/ai/build/cache/m2"
command -v corepack > /dev/null || npm -g install corepack
corepack enable

# server (no git checkout: build.sh only needs mvn)
cd $B/app/server
bash build.sh -DskipTests || exit 1

# client: 16G heap of build.sh is more than the RAM of the boards; no git (GIT_SHA)
cd $B/app/client
yarn install --immutable || exit 1
REACT_APP_CLIENT_LOG_LEVEL=ERROR NODE_OPTIONS=--max-old-space-size=6144 node --max-old-space-size=6144 scripts/build.js || exit 1
(cd packages/rts && bash build.sh) || exit 1
(cd packages/mcp && yarn run build) || exit 1

rm -rf $DIR
mkdir -p $DIR/server
cp -a $B/app/server/dist/. $DIR/server/
mv $DIR/server/server-*.jar $DIR/server/server.jar
cp -a build $DIR/editor
cp -a packages/rts/dist $DIR/rts
cp -a packages/mcp/dist $DIR/mcp
cp -a $B/deploy/docker/fs/opt/appsmith $DIR/opt
cd /home/ai/build
rm -rf $B
[ -f $DIR/server/server.jar ] && [ -f $DIR/editor/index.html ] && [ -d $DIR/rts ] || exit 1
