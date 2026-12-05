#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# As web/Dockerfile and worker/Dockerfile of the project: one pnpm workspace build (the worker has a rust napi module, toolchain of
# packages/native/rust-toolchain.toml), then the web standalone output in $DIR and the worker deployed in $DIR/worker;
# the prisma CLI and golang-migrate (clickhouse) for the migrations of the reset. No ai-gateway (optional).
FILE=langfuse-${VERSION}.tar.gz
B=/home/ai/build/$MODULE
cd /home/ai/build
WGET https://github.com/langfuse/langfuse/archive/refs/tags/${VERSION}.tar.gz $FILE
rm -rf $B
mkdir $B
tar -xzf $FILE -C $B --strip-components=1
apt-get -y install build-essential
# CARGO_BUILD_JOBS, turbo --concurrency=1 and a 4G heap: the parallel web + worker builds exhausted the 8G of the Pi5 (hang, watchdog reboot)
export RUSTUP_HOME=/home/ai/build/cache/rustup CARGO_HOME=/home/ai/build/cache/cargo
export CARGO_BUILD_JOBS=2
if [ ! -x $CARGO_HOME/bin/rustup ]; then
	curl -sSf https://sh.rustup.rs | sh -s -- -y --profile minimal --default-toolchain none --no-modify-path || exit 1
fi
export PATH=$CARGO_HOME/bin:/usr/local/bin:/usr/bin:/bin
cd $B
rustup toolchain install "$(sed -n 's/channel = "\(.*\)"/\1/p' packages/native/rust-toolchain.toml)" --profile minimal || exit 1
# pnpm of packageManager in the build cache (npx refuses to run in the project: devEngines requires pnpm)
P=/home/ai/build/cache/pnpm-12.16.1
[ -x $P/node_modules/.bin/pnpm ] || (cd /home/ai/build && npm install --prefix $P --no-save pnpm@12.16.1) || exit 1
PNPM=$P/node_modules/.bin/pnpm
$PNPM install --frozen-lockfile || exit 1
node ./packages/shared/clickhouse/scripts/prepare-migrations.mjs materialize ./packages/shared/clickhouse/migrations || exit 1
rm -f web/src/middleware.ts
DOCKER_BUILD=1 pnpm_config_verify_deps_before_run=false NEXT_TELEMETRY_DISABLED=1 NEXT_MANUAL_SIG_HANDLE=true CI=true NODE_OPTIONS=--max-old-space-size=4096 \
	$PNPM exec turbo run build --concurrency=1 --filter=web... --filter=worker... || exit 1
find web/.next/standalone -type f -name '*.nft.json' -delete

rm -rf $DIR
mkdir -p $DIR/web/.next $DIR/packages/shared/scripts $DIR/bin
cp -a web/.next/standalone/. $DIR/
cp -a web/.next/static $DIR/web/.next/
cp -a web/public web/next.config.mjs web/package.json $DIR/web/
cp -a packages/shared/prisma packages/shared/clickhouse $DIR/packages/shared/
cp -a packages/shared/scripts/cleanup.sql $DIR/packages/shared/scripts/
# Worker: production deploy, with the generated prisma client of the build (as worker/Dockerfile)
$PNPM --filter worker deploy --prod $DIR/worker || exit 1
C=$(find node_modules/.pnpm -path '*/node_modules/@prisma/client' -type d | head -n 1)
DC=$(find $DIR/worker/node_modules/.pnpm -path '*/node_modules/@prisma/client' -type d | head -n 1)
if [ -n "$C" ] && [ -n "$DC" ]; then
	rm -rf "$DC" "$(dirname "$(dirname "$DC")")/.prisma"
	cp -a "$C" "$DC"
	[ -d "$(dirname "$(dirname "$C")")/.prisma" ] && cp -a "$(dirname "$(dirname "$C")")/.prisma" "$(dirname "$(dirname "$DC")")/"
fi
npm install -g --prefix $DIR/prisma-cli --no-package-lock --no-save prisma@6.19.3 || exit 1
GOBIN=$DIR/bin CGO_ENABLED=0 GOFLAGS=-modcacherw GOPATH=/home/ai/build/cache/go /usr/local/bin/go install -trimpath -tags clickhouse -ldflags='-s -w' github.com/golang-migrate/migrate/v4/cmd/migrate@v4.19.1 || exit 1
