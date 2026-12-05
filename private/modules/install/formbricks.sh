#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# 4.7.3: the last version with only PostgreSQL (pgvector) + Redis; 5.x needs the hub and cube services, 6.x SpiceDB too.
# As apps/web/Dockerfile: pnpm workspace, database package then the next standalone of the web app in $DIR, the prisma CLI for
# the migrations of the start (apps/web/scripts/docker/next-start.sh: apply-migrations.js, create-saml-database.js, server.js).
# apps/web/uploads and apps/web/saml-connection live in /disk/admin/modules/formbricks
apt-get -y install postgresql-17-pgvector redis-server
FILE=formbricks-${VERSION}.tar.gz
B=/home/ai/build/$MODULE
cd /home/ai/build
WGET https://github.com/formbricks/formbricks/archive/refs/tags/${VERSION}.tar.gz $FILE
rm -rf $B
mkdir $B
tar -xzf $FILE -C $B --strip-components=1
cd $B
P=/home/ai/build/cache/pnpm-10.28.2
[ -x $P/node_modules/.bin/pnpm ] || (cd /home/ai/build && npm install --prefix $P --no-save pnpm@10.28.2) || exit 1
PNPM=$P/node_modules/.bin/pnpm
# turbo runs the pnpm of PATH
export PATH=$P/node_modules/.bin:$PATH TURBO_TELEMETRY_DISABLED=1
touch apps/web/.env
$PNPM install --ignore-scripts --frozen-lockfile || exit 1
$PNPM build --filter=@formbricks/database || exit 1
# The env validation of the build requires these three (never connected to)
DATABASE_URL=postgresql://formbricks:formbricks@localhost:5432/formbricks ENCRYPTION_KEY=0000000000000000000000000000000000000000000000000000000000000000 \
	REDIS_URL=redis://localhost:6379 NEXT_TELEMETRY_DISABLED=1 NODE_OPTIONS=--max-old-space-size=6144 \
	$PNPM build --filter=@formbricks/web... || exit 1
find apps/web/.next/standalone -type f -name '*.nft.json' -delete

rm -rf $DIR
mkdir -p $DIR/apps/web/.next $DIR/packages/database $DIR/node_modules
cp -a apps/web/.next/standalone/. $DIR/
cp -a apps/web/.next/static $DIR/apps/web/.next/
cp -a apps/web/public apps/web/next.config.mjs apps/web/package.json $DIR/apps/web/
cp -a apps/web/scripts/docker/next-start.sh $DIR/start.sh
cp -a packages/database/schema.prisma packages/database/dist packages/database/migration $DIR/packages/database/ || exit 1
# Loaded at runtime (not traced by next): as the COPY of the Dockerfile
for D in @prisma/client .prisma @paralleldrive/cuid2 uuid @noble/hashes zod pino pino-opentelemetry-transport pino-abstract-transport otlp-logger; do
	S=$(readlink -f node_modules/$D)
	[ -d "$S" ] || { echo "Missing node_modules/$D"; exit 1; }
	rm -rf $DIR/node_modules/$D
	mkdir -p $(dirname $DIR/node_modules/$D)
	cp -aL "$S" $DIR/node_modules/$D
done
npm install -g --prefix $DIR/prisma-cli --no-package-lock --no-save prisma@6 || exit 1
cd /home/ai/build
rm -rf $B
rm -rf $DIR/apps/web/uploads $DIR/apps/web/saml-connection
ln -sf /disk/admin/modules/formbricks/uploads $DIR/apps/web/uploads
ln -sf /disk/admin/modules/formbricks/saml-connection $DIR/apps/web/saml-connection
[ -f $DIR/apps/web/server.js ] && [ -f $DIR/packages/database/dist/scripts/apply-migrations.js ] || exit 1
