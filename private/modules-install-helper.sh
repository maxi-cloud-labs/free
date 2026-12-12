#!/bin/sh

MODULE=$(basename "$0" .sh)
VERSION=$(jq -r .version "$(dirname "$0")/../$MODULE.json" 2> /dev/null)
DIR=/usr/local/modules/$MODULE
# No "Do you want to continue? [Y/n]" when corepack downloads the yarn/pnpm of packageManager:
# once a module ran "corepack enable", every later yarn/pnpm call goes through corepack
export COREPACK_ENABLE_DOWNLOAD_PROMPT=0
# pip.sh of the rootfs being installed, or of the installed image when a module is rebuilt on a board
PIPSH=/home/ai/rootfs/usr/local/modules/_core_/pip.sh
[ -f "$PIPSH" ] || PIPSH=/usr/local/modules/_core_/pip.sh

WGET() {
	NAME=${2:-$(basename "$1")}
	mkdir -p /home/ai/build/cache/download
	if [ ! -s "/home/ai/build/cache/download/$NAME" ]; then
		wget -nv -O "/home/ai/build/cache/download/$NAME" "$1"
		echo "$NAME" >> /home/ai/build/cache/download/.wget-downloaded
	else
		echo "$NAME" >> /home/ai/build/cache/download/.wget-used
	fi
	ln -sf "/home/ai/build/cache/download/$NAME" .
}

# CLONE owner/repo [revision] [name]: the source tree of github.com/owner/repo at revision (tag, branch, commit, HEAD by default)
# in $CLONEDIR/name, without .git nor submodules. .clone records "owner/repo revision": an existing tree is kept when it matches,
# fetched again otherwise.
CLONE() {
	NAME=${3:-$(basename "$1")}
	REV=${2:-HEAD}
	C=${CLONEDIR:-/home/ai/build/cache/clone}/$NAME
	[ "$(cat "$C/.clone" 2> /dev/null)" = "$1 $REV" ] && return 0
	rm -rf "$C"
	mkdir -p "$C"
	G="git -c safe.directory=* -C $C"
	$G init -q
	$G remote add origin "https://github.com/$1"
	# Shallow fetch of the revision; a short commit hash can't be fetched by name: full fetch
	if $G fetch -q --depth 1 origin "$REV" 2> /dev/null; then
		$G checkout -q FETCH_HEAD || return 1
	else
		$G fetch -q --tags origin && $G checkout -q "$REV" || return 1
	fi
	rm -rf "$C/.git"
	echo "$1 $REV" > "$C/.clone"
}

echo "Installing $MODULE $VERSION"
