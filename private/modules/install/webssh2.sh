#!/bin/sh

MODULE=$(basename "$0" .sh)
VERSION=$(jq -r .version "$(dirname "$0")/../$MODULE.json")
echo "Installing $MODULE $VERSION"
DIR=/usr/local/modules/$MODULE

VERSION=`jq -r .version ../webssh2.json`
DIR=/usr/local/modules/webssh2
cd /home/ai/build
 wget -nv --show-progress --progress=bar:force:noscroll https://github.com/billchurch/webssh2/releases/download/webssh2-server-v$VERSION/webssh2-$VERSION.tar.gz
mkdir $DIR
tar -xzf webssh2-$VERSION.tar.gz -C $DIR
cd /usr/local/modules/webssh2
npm ci --omit=dev
ln -sf /etc/systemd/system/webssh2.service /etc/systemd/system/multi-user.target.wants/webssh2.service
