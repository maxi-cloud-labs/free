#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# The self-hosted AppFlowy Cloud (AGPL sources; no appflowy_ai: closed image, optional), as its docker-compose.yml with
# Apache2 for nginx: appflowy_cloud, appflowy_worker and admin_frontend (rust workspace, toolchain of rust-toolchain.toml)
# in $DIR/bin, gotrue (AppFlowy fork, go) in $DIR/bin/gotrue with its migrations, AppFlowy-Web (static) in $DIR/web.
# PostgreSQL + pgvector, Redis, the S3 of the minio module. Version: AppFlowy-Cloud tag
# AppFlowy-Cloud 0.9.64 is the last open-source server (2025-07, then a commercial codebase): AppFlowy-Web from 0.19.12
# (atomic creation, #626 2026-10-14) posts to /api/workspace/{id}/v2/... routes it lacks ("Update the server to use this
# creation feature" on a new page or space). 0.19.11 is the last one without
WEB=0.19.11
apt-get -y install build-essential protobuf-compiler lld clang pkg-config libssl-dev postgresql-17-pgvector redis-server || exit 1
[ -x /usr/local/bin/go ] || "$(dirname "$0")/golang.sh" || exit 1
FILE=appflowy-cloud-${VERSION}.tar.gz
B=/home/ai/build/$MODULE
cd /home/ai/build
WGET https://github.com/AppFlowy-IO/AppFlowy-Cloud/archive/refs/tags/${VERSION}.tar.gz $FILE
rm -rf $B $B-gotrue $B-web
mkdir $B
tar -xzf $FILE -C $B --strip-components=1
export RUSTUP_HOME=/home/ai/build/cache/rustup CARGO_HOME=/home/ai/build/cache/cargo GOPATH=/home/ai/build/cache/go GOFLAGS=-modcacherw
# 2 jobs: the rust release builds exhausted the 8G of the Pi5 otherwise
export CARGO_BUILD_JOBS=2 SQLX_OFFLINE=true
if [ ! -x $CARGO_HOME/bin/rustup ]; then
	curl -sSf https://sh.rustup.rs | sh -s -- -y --profile minimal --default-toolchain none --no-modify-path || exit 1
fi
export PATH=$CARGO_HOME/bin:$PATH
cd $B
# libprotobuf-dev (the well-known types google/protobuf/*.proto) can't be installed: mysql installs the libprotobuf-lite32t64
# of Ubuntu (3.21.12-17). Its include files are extracted from the deb, protoc gets them through a wrapper (prost-build: PROTOC)
mkdir -p $B/protobuf
(cd $B/protobuf && apt-get download libprotobuf-dev && dpkg-deb -x libprotobuf-dev_*.deb .) || exit 1
[ -f $B/protobuf/usr/include/google/protobuf/wrappers.proto ] || exit 1
printf '#!/bin/sh\nexec /usr/bin/protoc -I%s "$@"\n' $B/protobuf/usr/include > $B/protobuf/protoc
chmod 755 $B/protobuf/protoc
export PROTOC=$B/protobuf/protoc
rustup toolchain install "$(sed -n 's/channel = "\(.*\)"/\1/p' rust-toolchain.toml)" --profile minimal || exit 1
cargo build --release --bin appflowy_cloud || exit 1
(cd services/appflowy-worker && cargo build --release --bin appflowy_worker) || exit 1
(cd admin_frontend && cargo build --release --bin admin_frontend) || exit 1
rm -rf $DIR
mkdir -p $DIR/bin
cp -a target/release/appflowy_cloud target/release/appflowy_worker target/release/admin_frontend $DIR/bin/ || exit 1
# admin_frontend serves its assets and templates from its working directory
mkdir -p $DIR/admin
cp -a admin_frontend/assets $DIR/admin/
[ -d admin_frontend/templates ] && cp -a admin_frontend/templates $DIR/admin/
cp -a migrations email_template $DIR/ 2> /dev/null
cp -a deploy.env $DIR/deploy.env.default

# gotrue (docker/gotrue/Dockerfile: the AppFlowy fork of supabase auth)
CLONE AppFlowy-IO/auth 0.8.0 appflowy-gotrue || exit 1
cp -a /home/ai/build/cache/clone/appflowy-gotrue $B-gotrue
(cd $B-gotrue && CGO_ENABLED=0 /usr/local/bin/go build -trimpath -ldflags "-s -w" -o $DIR/bin/gotrue .) || exit 1
mkdir -p $DIR/gotrue
cp -a $B-gotrue/migrations $DIR/gotrue/
cp -a $B/docker/gotrue/start.sh $DIR/gotrue/start.sh.default

# web
CLONE AppFlowy-IO/AppFlowy-Web $WEB appflowy-web || exit 1
cp -a /home/ai/build/cache/clone/appflowy-web $B-web
cd $B-web
P=/home/ai/build/cache/pnpm-10.9.0
[ -x $P/node_modules/.bin/pnpm ] || (cd /home/ai/build && npm install --prefix $P --no-save pnpm@10.9.0) || exit 1
$P/node_modules/.bin/pnpm install --frozen-lockfile || exit 1
NODE_OPTIONS=--max-old-space-size=6144 APPFLOWY_WEB_VERSION=$WEB NODE_ENV=production $P/node_modules/.bin/pnpm run build || exit 1
cp -a dist $DIR/web
cp -a docker/nginx.conf docker/entrypoint.sh $DIR/web/ 2> /dev/null
cd /home/ai/build
rm -rf $B $B-gotrue $B-web
[ -x $DIR/bin/appflowy_cloud ] && [ -x $DIR/bin/gotrue ] && [ -f $DIR/web/index.html ] || exit 1
