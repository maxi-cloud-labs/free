#!/bin/sh

MODULE=$(basename "$0" .sh)
VERSION=$(jq -r .version "$(dirname "$0")/../$MODULE.json")
echo "Installing $MODULE $VERSION"
DIR=/usr/local/modules/$MODULE

apt-get -y install python3-venv python3-intelhex python3-certbot-apache python3-setuptools python3-attr python3-wheel python3-wheel-whl cython3 python3-dateutil python3-sniffio python3-astroid python3-tomlkit python3-isort python3-mccabe python3-platformdirs python3-serial python3-dill python3-dotenv python3-pytzdata

install() {
	cd /home/ai/build
	wget -nv --show-progress --progress=bar:force:noscroll https://www.python.org/ftp/python/$1/Python-$1.tar.xz
	tar -xpf Python-$1.tar.xz
	cd Python-$1
	./configure --enable-optimizations
	make -j 2
	make altinstall
}

install 3.11.18 > /dev/null
install 3.12.16 > /dev/null
install 3.14.9 > /dev/null
