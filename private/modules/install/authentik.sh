#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# As lifecycle/container/Dockerfile of the project, natively: the web UI (pnpm), the rust server (rustup toolchain of rust-toolchain.toml),
# then the python venv (uv, python 3.14 of the python module) synced directly in $DIR, where the workspace packages are installed as editable
V=${VERSION#version/}
FILE=authentik-${V}.tar.gz
B=/home/ai/build/$MODULE
cd /home/ai/build
WGET https://github.com/goauthentik/authentik/archive/refs/tags/${VERSION}.tar.gz $FILE
WGET https://github.com/astral-sh/uv/releases/download/0.13.4/uv-aarch64-unknown-linux-gnu.tar.gz uv-0.13.4-aarch64.tar.gz
rm -rf $B
mkdir $B
tar -xzf $FILE -C $B --strip-components=1
mkdir -p /home/ai/build/cache/bin
tar -xzf uv-0.13.4-aarch64.tar.gz -C /home/ai/build/cache/bin --strip-components=1
apt-get -y install build-essential pkg-config libffi-dev libxslt1-dev libxml2-dev libxmlsec1-dev zlib1g-dev libpq-dev krb5-multidev libkrb5-dev heimdal-multidev libclang-dev libltdl-dev cmake clang libmaxminddb0 libkadm5clnt-mit12 libltdl7 libxslt1.1

# Web UI
cd $B/web
corepack enable
export NODE_OPTIONS=--max-old-space-size=6144 NODE_ENV=production
corepack pnpm install --frozen-lockfile || exit 1
corepack pnpm run build || exit 1
corepack pnpm run build:sfe || exit 1
unset NODE_OPTIONS NODE_ENV

# Rust server (it embeds web/dist/standalone/loading/startup.html)
export RUSTUP_HOME=/home/ai/build/cache/rustup CARGO_HOME=/home/ai/build/cache/cargo
if [ ! -x $CARGO_HOME/bin/rustup ]; then
	curl -sSf https://sh.rustup.rs | sh -s -- -y --profile minimal --default-toolchain none --no-modify-path || exit 1
fi
export PATH=$CARGO_HOME/bin:/usr/local/bin:/usr/bin:/bin
cd $B
rustup toolchain install "$(sed -n 's/channel = "\(.*\)"/\1/p' rust-toolchain.toml)" --profile minimal || exit 1
AWS_LC_FIPS_SYS_CC=clang cargo build --package authentik --no-default-features --features core --locked --release -j 4 || exit 1

# Runtime tree, then the venv in it
rm -rf $DIR
mkdir -p $DIR/bin $DIR/web $DIR/packages
install -m 755 target/release/authentik $DIR/bin/authentik
cp -a authentik lifecycle blueprints schemas locale manage.py pyproject.toml uv.lock $DIR/
cp -a packages/ak-guardian packages/django-channels-postgres packages/django-dramatiq-postgres packages/django-postgres-cache $DIR/packages/
cp -a web/dist web/authentik web/robots.txt web/security.txt $DIR/web/
cd $DIR
UV_PROJECT_ENVIRONMENT=$DIR/.venv UV_COMPILE_BYTECODE=1 UV_LINK_MODE=copy UV_PYTHON_DOWNLOADS=0 UV_CACHE_DIR=/home/ai/build/cache/uv \
	/home/ai/build/cache/bin/uv sync --locked --no-install-project --no-dev --python /usr/local/bin/python3.14 || exit 1
rm -f pyproject.toml uv.lock
# Uploaded files (icons, media) are writable on /disk
ln -sfn /disk/admin/modules/authentik/data $DIR/data
