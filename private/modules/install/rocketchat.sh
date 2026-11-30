#!/bin/sh

MODULE=$(basename "$0" .sh)
VERSION=$(jq -r .version "$(dirname "$0")/../$MODULE.json")
echo "Installing $MODULE $VERSION"
DIR=/usr/local/modules/$MODULE

cd /home/ai/build
 wget -nv --show-progress --progress=bar:force:noscroll https://cdn-download.rocket.chat/build/rocket.chat-8.1.1.tgz
mkdir rocketchat
tar -xzf rocket.chat-*.tgz -C rocketchat
cd rocketchat/bundle/programs/server
npm install
cp -a /home/ai/build/rocketchat/bundle /usr/local/modules/rocketchat
