#!/bin/sh

MODULE=$(basename "$0" .sh)
VERSION=$(jq -r .version "$(dirname "$0")/../$MODULE.json")
echo "Installing $MODULE $VERSION"
DIR=/usr/local/modules/$MODULE

MODULE=$(basename "$0" .sh)
VERSION=`jq -r .version $(dirname $0)/../$MODULE.json`
echo "Installing $MODULE $VERSION"
DIR=/usr/local/modules/$MODULE

cd /home/ai/build
 wget -nv --show-progress --progress=bar:force:noscroll https://github.com/gvisor/gvisor/releases/download/release-$VERSION/gvisor-aarch64.tar.bz2
mkdir $DIR
tar -xpf gvisor-aarch64.tar.bz2 -C $DIR
