#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# As manage.sh build-{backend,frontend,exporter}-bundle with the tools of docker/devenv/Dockerfile in the build cache
# (clojure CLI, babashka, rust 1.91 + wasm32-unknown-emscripten and emsdk 4.0.6 for render-wasm), JDK 25 of apt:
# - backend: $DIR/backend (penpot.jar, run.sh; java of openjdk-25-jre-headless)
# - frontend: $DIR/frontend, static (Apache2 as the nginx of Dockerfile.frontend: /api, /ws/notifications to the backend)
# - exporter (PDF/PNG exports, playwright on the apt chromium): $DIR/exporter
# PostgreSQL, Redis. Assets in /disk/admin/modules/penpot (PENPOT_OBJECTS_STORAGE_FS_DIRECTORY)
# python3-tabulate: backend/manage.py (create-profile of the reset)
apt-get -y install openjdk-25-jdk-headless postgresql redis-server chromium rlwrap python3-tabulate
FILE=penpot-${VERSION}.tar.gz
B=/home/ai/build/$MODULE
T=/home/ai/build/cache/penpot-tools
cd /home/ai/build
WGET https://github.com/penpot/penpot/archive/refs/tags/${VERSION}.tar.gz $FILE
rm -rf $B
mkdir $B
tar -xzf $FILE -C $B --strip-components=1
mkdir -p $T/bin
export RUSTUP_HOME=$T/rustup CARGO_HOME=$T/cargo JAVA_HOME=/usr/lib/jvm/java-25-openjdk-arm64
export PATH=$T/bin:$CARGO_HOME/bin:$PATH NODE_ENV=production COREPACK_ENABLE_DOWNLOAD_PROMPT=0
if [ ! -x $T/bin/clojure ]; then
	curl -fsSL https://download.clojure.org/install/linux-install-1.12.4.1602.sh -o /tmp/clojure-install.sh || exit 1
	bash /tmp/clojure-install.sh --prefix $T || exit 1
	rm -f /tmp/clojure-install.sh
fi
if [ ! -x $T/bin/bb ]; then
	curl -fsSL https://github.com/babashka/babashka/releases/download/v1.12.208/babashka-1.12.208-linux-aarch64-static.tar.gz | tar -xz -C $T/bin || exit 1
fi
if [ ! -x $CARGO_HOME/bin/rustup ]; then
	curl -sSf https://sh.rustup.rs | sh -s -- -y --profile minimal --default-toolchain 1.91.0 --no-modify-path || exit 1
fi
rustup target add wasm32-unknown-emscripten --toolchain 1.91.0 || exit 1
if [ ! -f $T/emsdk/emsdk_env.sh ]; then
	git clone -q https://github.com/emscripten-core/emsdk.git $T/emsdk || exit 1
	(cd $T/emsdk && ./emsdk install 4.0.6 && ./emsdk activate 4.0.6) || exit 1
fi
command -v corepack > /dev/null || npm -g install corepack
corepack enable

cd $B
sed -i "s|/opt/emsdk|$T/emsdk|" render-wasm/build
export EM_CACHE=$T/emsdk_cache
(cd backend && bash scripts/build $VERSION) || exit 1
(cd frontend && bash scripts/build $VERSION) || exit 1
(cd exporter && bash scripts/build $VERSION) || exit 1

rm -rf $DIR
mkdir -p $DIR
cp -a backend/target/dist $DIR/backend
cp -a frontend/target/dist $DIR/frontend
cp -a exporter/target $DIR/exporter
echo $VERSION > $DIR/frontend/version.txt
# exporter: production dependencies, the browser of playwright is the apt chromium (no download)
(cd $DIR/exporter && PLAYWRIGHT_SKIP_BROWSER_DOWNLOAD=1 yarn workspaces focus --production 2> /dev/null || PLAYWRIGHT_SKIP_BROWSER_DOWNLOAD=1 yarn install) || exit 1
cd /home/ai/build
rm -rf $B
[ -f $DIR/backend/penpot.jar ] && [ -f $DIR/frontend/index.html ] && [ -f $DIR/exporter/app.js ] || exit 1
