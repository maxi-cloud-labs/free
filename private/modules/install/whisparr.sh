#!/bin/sh

MODULE=$(basename "$0" .sh)
VERSION=$(jq -r .version "$(dirname "$0")/../$MODULE.json")
echo "Installing $MODULE $VERSION"
DIR=/usr/local/modules/$MODULE

cd /home/ai/build
 wget -nv --show-progress --progress=bar:force:noscroll -O Whisparr.linux.tar.gz "http://whisparr.servarr.com/v1/update/nightly/updatefile?os=linux&runtime=netcore&arch=arm64"
tar -xzf Whisparr*linux*.tar.gz
mv Whisparr /usr/local/modules/whisparr
