#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# Frontend (this repository), backend and proxy (their own repositories, cached in /home/ai/build/cache/clone)
cd /home/ai/build/cache/clone/piped
pnpm install --frozen-lockfile
sync
echo 3 > /proc/sys/vm/drop_caches
sed -i -e "s|sourcemap: true,|sourcemap: true, minify: 'esbuild',|" vite.config.js
pnpm run build
find dist -type f -exec sed -i -e 's@https://pipedapi.kavin.rocks@" + window.location.origin + "/_api_@g'  {} \;
find dist -type f -exec sed -i -e 's@https://pipedproxy.kavin.rocks@" + window.location.origin + "/_proxy_@g' {} \;
rm -rf $DIR
mkdir -p $DIR/pipedbackend/build/libs
cp -a dist $DIR/

CLONE TeamPiped/Piped-Backend HEAD pipedbackend
cd /home/ai/build/cache/clone/pipedbackend
sync
echo 3 > /proc/sys/vm/drop_caches
# JDK 21 of the java module: the gradle of the project can't read the class files of JDK 25 ("major version 69")
JAVA_HOME=/usr/lib/jvm/java-21-openjdk-arm64 ./gradlew shadowJar || exit 1
cp build/libs/piped-1.0-all.jar $DIR/pipedbackend/build/libs/

CLONE TeamPiped/piped-proxy HEAD pipedproxy
cd /home/ai/build/cache/clone/pipedproxy
apt-get -y install -t trixie-backports rustc cargo
sync
echo 3 > /proc/sys/vm/drop_caches
cargo build --release
cp target/release/piped-proxy /usr/local/bin/
