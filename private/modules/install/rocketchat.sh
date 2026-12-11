#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

FILE=rocket.chat-${VERSION}.tgz
cd /home/ai/build
WGET https://cdn-download.rocket.chat/build/$FILE
# A rebuild over an installed module: cp -a into an existing $DIR copied the bundle into $DIR/bundle
rm -rf rocketchat $DIR
mkdir rocketchat
tar -xzf $FILE -C rocketchat
cd rocketchat/bundle/programs/server
npm install || exit 1
cp -a /home/ai/build/rocketchat/bundle $DIR
