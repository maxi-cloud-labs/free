#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# No arm64 binary: built from the source, with the rust of trixie-backports (rust-version 1.97.1)
apt-get -y install -t trixie-backports rustc cargo
apt-get -y install pkg-config libssl-dev
FILE=vaultwarden-${VERSION}.tar.gz
WEB=bw_web_v2026.10.1.tar.gz
cd /home/ai/build
WGET https://github.com/dani-garcia/vaultwarden/archive/refs/tags/${VERSION}.tar.gz $FILE
WGET https://github.com/dani-garcia/bw_web_builds/releases/download/v2026.10.1/$WEB
rm -rf /home/ai/build/vaultwarden $DIR
mkdir /home/ai/build/vaultwarden $DIR
tar -xzf $FILE -C /home/ai/build/vaultwarden --strip-components=1
cd /home/ai/build/vaultwarden
sync
echo 3 > /proc/sys/vm/drop_caches
cargo build --release --features sqlite
RET=$?
if [ $RET = 0 ]; then
	echo "**CLEANING**"
	cp target/release/vaultwarden /usr/local/bin/
	cd /home/ai/build
	rm -rf /home/ai/build/vaultwarden
fi
tar -xzf /home/ai/build/$WEB -C $DIR
