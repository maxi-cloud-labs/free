#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

FILE=transform-${VERSION}.tar.gz
cd /home/ai/build
WGET https://github.com/ritz078/transform/archive/${VERSION}.tar.gz $FILE
# Built in /home/ai/build/$MODULE, then copied to $DIR
rm -rf /home/ai/build/$MODULE
mkdir /home/ai/build/$MODULE
tar -xzf $FILE -C /home/ai/build/$MODULE --strip-components=1
cd /home/ai/build/$MODULE
# engines wants node 16, also for the yarn run of postinstall-postinstall
export YARN_IGNORE_ENGINES=true
# The esm loader of @digitalbazaar/http-client (jsonld) crashes on node 24: build (and run) with the node 20 of trixie
apt-get -y install nodejs
export PATH=/usr/bin:$PATH
yarn install --frozen-lockfile --ignore-engines
NODE_OPTIONS=--openssl-legacy-provider NEXT_TELEMETRY_DISABLED=1 yarn build
RET=$?
if [ $RET = 0 ]; then
	echo "**CLEANING**"
	yarn install --production --frozen-lockfile --ignore-engines --ignore-scripts
	rm -rf .next/cache
fi
rm -rf $DIR
rsync -a --exclude .git /home/ai/build/$MODULE/ $DIR/
