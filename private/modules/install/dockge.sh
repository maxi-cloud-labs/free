#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

FILE=dockge-${VERSION}.tar.gz
cd /home/ai/build
WGET https://github.com/louislam/dockge/archive/refs/tags/${VERSION}.tar.gz $FILE
# Built in /home/ai/build/$MODULE, then copied to $DIR
rm -rf /home/ai/build/$MODULE
mkdir /home/ai/build/$MODULE
tar -xzf $FILE -C /home/ai/build/$MODULE --strip-components=1
cd /home/ai/build/$MODULE
# node-pty 0.11 doesn't build with node 24
jq '.dependencies["@homebridge/node-pty-prebuilt-multiarch"] = "0.15.0"' package.json > package.json.new && mv package.json.new package.json
npm install
npm run build:frontend
RET=$?
if [ $RET = 0 ]; then
	echo "**CLEANING**"
	npm prune --omit=dev
fi
rm -rf $DIR
rsync -a --exclude .git /home/ai/build/$MODULE/ $DIR/
