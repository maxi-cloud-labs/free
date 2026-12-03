#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

apt-get -y install ruby ruby-dev

# Newer rubies for the rails modules (docuseal 4.0, huginn/maybe 3.4), each in its own prefix: /usr/local/ruby-X.Y/bin/{ruby,gem,bundle}
apt-get -y install libyaml-dev libssl-dev libffi-dev zlib1g-dev libreadline-dev libgdbm-dev libgmp-dev

install() {
	cd /home/ai/build
	WGET https://cache.ruby-lang.org/pub/ruby/${1%.*}/ruby-$1.tar.gz
	rm -rf ruby-$1
	tar -xzf ruby-$1.tar.gz
	cd ruby-$1
	./configure --prefix=/usr/local/ruby-${1%.*} --disable-install-doc --enable-shared
	make -j 4 || return 1
	rm -rf /usr/local/ruby-${1%.*}
	make install
	cd /home/ai/build
	rm -rf ruby-$1
}

install 3.4.13 > /dev/null
install 4.0.10 > /dev/null
