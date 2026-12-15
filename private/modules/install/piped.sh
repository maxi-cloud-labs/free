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

# Pinned commits: CLONE keeps a cached HEAD forever (its marker is "HEAD"), a commit is fetched again when it changes
# The extractor of YouTube: the fork pinned by Piped (FireMasterK, 2026-05) no longer gets any stream ("Could not get any
# stream"). Head of PR #895 (TeamPiped/Piped-Backend, reviewed 2026-12-14: on 6d0ad069, upstream NewPipeExtractor v0.27.1 + nanojson,
# API renames getContent() -> content(), removed PoTokenProvider methods), fetched through the base repository by its full hash
CLONE TeamPiped/Piped-Backend 1d620f3dffb0b134a297f95312aa1b10b11647d0 pipedbackend || exit 1
cd /home/ai/build/cache/clone/pipedbackend
grep -q "TeamNewPipe:NewPipeExtractor:v0.27.1" build.gradle || exit 1
sync
echo 3 > /proc/sys/vm/drop_caches
# JDK 21 of the java module: the gradle of the project can't read the class files of JDK 25 ("major version 69")
JAVA_HOME=/usr/lib/jvm/java-21-openjdk-arm64 ./gradlew shadowJar || exit 1
cp build/libs/piped-1.0-all.jar $DIR/pipedbackend/build/libs/

CLONE TeamPiped/piped-proxy c029b08 pipedproxy
cd /home/ai/build/cache/clone/pipedproxy
apt-get -y install -t trixie-backports rustc cargo
sync
echo 3 > /proc/sys/vm/drop_caches
cargo build --release
cp target/release/piped-proxy /usr/local/bin/
