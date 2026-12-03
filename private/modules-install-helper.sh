#!/bin/sh

MODULE=$(basename "$0" .sh)
VERSION=$(jq -r .version "$(dirname "$0")/../$MODULE.json")
DIR=/usr/local/modules/$MODULE

WGET() {
	NAME=${2:-$(basename "$1")}
	mkdir -p /home/ai/build/cache/download
	if [ ! -s "/home/ai/build/cache/download/$NAME" ]; then
		wget -nv -O "/home/ai/build/cache/download/$NAME" "$1"
	fi
	cp "/home/ai/build/cache/download/$NAME" .
}

CLONE() {
	NAME=${3:-$(basename "$1")}
	C=/home/ai/build/cache/clone/$NAME
	mkdir -p /home/ai/build/cache/clone
	if [ ! -d "$C/.git" ]; then
		git clone "https://github.com/$1" "$C" || return 1
	fi
	if [ -n "$2" ] && [ "$2" != "HEAD" ]; then
		if ! git -c safe.directory="$C" -C "$C" checkout -q -f "$2"; then
			git -c safe.directory="$C" -C "$C" fetch -q --tags origin
			git -c safe.directory="$C" -C "$C" checkout -q -f "$2" || return 1
		fi
	fi
}

echo "Installing $MODULE $VERSION"
