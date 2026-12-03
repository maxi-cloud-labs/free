#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

FILE=audiobookshelf-${VERSION}.tar.gz
cd /home/ai/build
WGET https://github.com/advplyr/audiobookshelf/archive/refs/tags/${VERSION}.tar.gz $FILE
# Built in /home/ai/build/$MODULE, then copied to $DIR
rm -rf /home/ai/build/$MODULE
mkdir /home/ai/build/$MODULE
tar -xzf $FILE -C /home/ai/build/$MODULE --strip-components=1
cd /home/ai/build/$MODULE/client
npm ci
npm run generate
RET=$?
if [ $RET = 0 ]; then
	echo "**CLEANING**"
	rm -rf node_modules
fi
cd /home/ai/build/$MODULE
# The root lockfile lacks fsevents: npm ci refuses it
npm install --omit=dev
rm -rf $DIR
rsync -a --exclude .git /home/ai/build/$MODULE/ $DIR/
