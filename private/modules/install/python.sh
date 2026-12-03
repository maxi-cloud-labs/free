#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

apt-get -y install python3-venv python3-intelhex python3-certbot-apache python3-setuptools python3-attr python3-wheel python3-wheel-whl cython3 python3-dateutil python3-sniffio python3-astroid python3-tomlkit python3-isort python3-mccabe python3-platformdirs python3-serial python3-dill python3-dotenv python3-pytzdata

# Headers of the optional stdlib modules (sqlite3, bz2, lzma, readline, curses, dbm), or they are silently left out
apt-get -y install libsqlite3-dev libbz2-dev liblzma-dev libreadline-dev libncurses-dev libgdbm-dev libgdbm-compat-dev uuid-dev libffi-dev zlib1g-dev libssl-dev

install() {
	cd /home/ai/build
	WGET https://www.python.org/ftp/python/$1/Python-$1.tar.xz
	rm -rf Python-$1
	tar -xpf Python-$1.tar.xz
	cd Python-$1
	./configure --enable-optimizations
	make -j 4
	make altinstall
}

install 3.11.18 > /dev/null
install 3.12.16 > /dev/null
install 3.14.9 > /dev/null
