#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# As .github/workflows/build-images.yml + .github/deployment/node/Dockerfile of the project: web/admin/mobile builds,
# the rust napi module of the server (toolchain of rust-toolchain.toml), the server build, its production node_modules
# and prisma client, then the server tree with the frontends in static/
FILE=affine-${VERSION}.tar.gz
B=/home/ai/build/$MODULE
cd /home/ai/build
WGET https://github.com/toeverything/AFFiNE/archive/refs/tags/${VERSION}.tar.gz $FILE
rm -rf $B
mkdir $B
tar -xzf $FILE -C $B --strip-components=1
# pgvector for the embeddings tables of the migrations
apt-get -y install build-essential clang openssl libjemalloc2 postgresql-17-pgvector
export RUSTUP_HOME=/home/ai/build/cache/rustup CARGO_HOME=/home/ai/build/cache/cargo
if [ ! -x $CARGO_HOME/bin/rustup ]; then
	curl -sSf https://sh.rustup.rs | sh -s -- -y --profile minimal --default-toolchain none --no-modify-path || exit 1
fi
export PATH=$CARGO_HOME/bin:/usr/local/bin:/usr/bin:/bin
cd $B
rustup toolchain install "$(sed -n 's/channel = "\(.*\)"/\1/p' rust-toolchain.toml)" --profile minimal || exit 1
# No [Y/n] prompt when corepack downloads the yarn version of packageManager
export COREPACK_ENABLE_DOWNLOAD_PROMPT=0
corepack enable
export NODE_OPTIONS=--max-old-space-size=6144 BUILD_TYPE=stable
yarn install || exit 1
# The html plugin of the frontend builds reads the commit of a git repository (and exits 0 when it fails)
git init -q && git -c user.name=build -c user.email=build@localhost commit -q --allow-empty -m "${VERSION}" || exit 1
yarn affine @affine/web build || exit 1
yarn affine @affine/admin build || exit 1
yarn affine @affine/mobile build || exit 1
for F in apps/web admin apps/mobile; do
	[ -f packages/frontend/$F/dist/index.html ] || exit 1
done
yarn workspace @affine/server-native build --target aarch64-unknown-linux-gnu || exit 1
mv packages/backend/native/server-native.node packages/backend/native/server-native.arm64.node
# Only the arm64 binding is built (rspack resolves all the requires of index.js)
echo "module.exports = require('./server-native.arm64.node');" > packages/backend/native/index.js
yarn workspace @affine/server build || exit 1
[ -f packages/backend/server/dist/main.js ] || exit 1
yarn workspaces focus @affine/server --production || exit 1
yarn workspace @affine/server prisma generate || exit 1
rm -rf packages/backend/server/node_modules
mv node_modules packages/backend/server/

rm -rf $DIR
cp -a packages/backend/server $DIR
cp -a packages/frontend/apps/web/dist $DIR/static
cp -a packages/frontend/admin/dist $DIR/static/admin
cp -a packages/frontend/apps/mobile/dist $DIR/static/mobile
AFFINE_DOCKER_CLEAN=1 TARGETARCH=arm64 APP_ROOT=$DIR node $DIR/scripts/docker-clean.mjs || exit 1
# The graphql module writes src/schema.gql at every start
rm -rf $DIR/src
ln -sfn /disk/admin/modules/affine/src $DIR/src
