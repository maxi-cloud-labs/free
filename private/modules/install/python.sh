#!/bin/sh

MODULE=$(basename "$0" .sh)
VERSION=$(jq -r .version "$(dirname "$0")/../$MODULE.json")
echo "Installing $MODULE $VERSION"
DIR=/usr/local/modules/$MODULE

install() {
	cd /home/ai/build
	wget -nv --show-progress --progress=bar:force:noscroll https://www.python.org/ftp/python/$1/Python-$1.tar.xz
	tar -xpf Python-$1.tar.xz
	cd Python-$1
	./configure --enable-optimizations
	make -j 2
	make altinstall
}

install 3.11.18
install 3.12.16
install 3.14.9
