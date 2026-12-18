#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# The self-hosted AppFlowy Cloud (AGPL sources; no appflowy_ai: closed image, optional), as its docker-compose.yml with
# Apache2 for nginx: appflowy_cloud, appflowy_worker and admin_frontend (rust workspace, toolchain of rust-toolchain.toml)
# in $DIR/bin, gotrue (AppFlowy fork, go) in $DIR/bin/gotrue with its migrations, AppFlowy-Web (static) in $DIR/web.
# PostgreSQL + pgvector, Redis, the S3 of the minio module. Version: AppFlowy-Cloud tag
# AppFlowy-Cloud 0.9.64 is the last open-source server (2025-07-04, then a commercial codebase): the later AppFlowy-Web call
# routes it lacks (0.19.11, setup 2026-12-16: 404 on /api/server-info, /view, /spaces, /sharing, notifications; a new space
# fails). The web of the same day (main 2025-07-04, merge of its first docker build), no tag between v0.1.18 and 0.9.136
WEB=511731ffe77f863305d224db27bb98a0b34a183d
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
# The servers are read at build time (AF_BASE_URL..., default test.appflowy.cloud): the origin of the page instead, as the
# Apache routes /api, /gotrue/ and /ws of the module
sed -i -e "s#import.meta.env.AF_BASE_URL || 'https://test.appflowy.cloud'#window.location.origin#" \
	-e "s#import.meta.env.AF_GOTRUE_URL || 'https://test.appflowy.cloud/gotrue'#window.location.origin + '/gotrue'#" \
	-e "s#import.meta.env.AF_WS_URL || 'wss://test.appflowy.cloud/ws/v1'#window.location.origin.replace(/^http/, 'ws') + '/ws/v1'#" \
	src/components/main/app.hooks.ts
grep -q "test.appflowy.cloud" src/components/main/app.hooks.ts && { echo "appflowy: web server URL patch failed"; exit 1; }
# Autologin (appflowy.json): the email and password steps get the data-testid of the later versions, their buttons onClick
# instead of onMouseDown (login.js clicks with .click(), which fires no mousedown)
sed -i -e "s#type={'email'}#type={'email'} data-testid={'login-email-input'}#" \
	-e "s#<Button variant={'outline'} onMouseDown={handleSubmitPassword}#<Button variant={'outline'} data-testid={'login-password-button'} onClick={handleSubmitPassword}#" \
	src/components/login/EmailLogin.tsx
sed -i -e "s#<PasswordInput\$#<PasswordInput data-testid={'password-input'}#" \
	-e "s#<Button size={'lg'} className={'w-full'} onMouseDown={handleSubmit}>#<Button size={'lg'} className={'w-full'} data-testid={'password-submit-button'} onClick={handleSubmit}>#" \
	src/components/login/EnterPassword.tsx
[ "$(cat src/components/login/EmailLogin.tsx src/components/login/EnterPassword.tsx | grep -c "data-testid")" = 4 ] || { echo "appflowy: autologin patch failed"; exit 1; }
P=/home/ai/build/cache/pnpm-10.9.0
[ -x $P/node_modules/.bin/pnpm ] || (cd /home/ai/build && npm install --prefix $P --no-save pnpm@10.9.0) || exit 1
$P/node_modules/.bin/pnpm install --frozen-lockfile || exit 1
NODE_OPTIONS=--max-old-space-size=6144 APPFLOWY_WEB_VERSION=$WEB NODE_ENV=production $P/node_modules/.bin/pnpm run build || exit 1
cp -a dist $DIR/web
cp -a docker/nginx.conf docker/entrypoint.sh $DIR/web/ 2> /dev/null
cd /home/ai/build
rm -rf $B $B-gotrue $B-web
[ -x $DIR/bin/appflowy_cloud ] && [ -x $DIR/bin/gotrue ] && [ -f $DIR/web/index.html ] || exit 1
