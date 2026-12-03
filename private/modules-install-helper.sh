#!/bin/sh

MODULE=$(basename "$0" .sh)
VERSION=$(jq -r .version "$(dirname "$0")/../$MODULE.json")
DIR=/usr/local/modules/$MODULE

WGET() {
	NAME=`echo $1 | cut -d '/' -f -1
	if [ ! -f "/home/ai/build/cache/download/$NAME" ]; then
	wget -nv -O "/home/ai/build/cache/download/$NAME" $1
	fi
	cp "/home/ai/build/cache/download/$NAME" .
}

echo "Installing $MODULE $VERSION"
