#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# Rallly (lukevella/rallly, not the OpenStack "rally" package of Debian): as its Dockerfile, the Next.js standalone server of
# apps/web (self-hosted build) and the prisma CLI for the migrations at start. Node 24 of the node module, pnpm of packageManager
FILE=rally-${VERSION}.tar.gz
cd /home/ai/build
WGET https://github.com/lukevella/rallly/archive/refs/tags/${VERSION}.tar.gz $FILE
rm -rf /home/ai/build/$MODULE
mkdir /home/ai/build/$MODULE
tar -xzf $FILE -C /home/ai/build/$MODULE --strip-components=1
cd /home/ai/build/$MODULE
PNPMV=$(jq -r .packageManager package.json | sed "s/^pnpm@//; s/+.*//")
P=/home/ai/build/cache/pnpm-$PNPMV
[ -x $P/node_modules/.bin/pnpm ] || (cd /home/ai/build && npm install --prefix $P --no-save pnpm@$PNPMV) || exit 1
CI=true HUSKY=0 $P/node_modules/.bin/pnpm install --frozen-lockfile || exit 1
$P/node_modules/.bin/pnpm db:generate || exit 1
# No base URL in the bundle: the browser uses its origin, the server reads NEXT_PUBLIC_BASE_URL at runtime (env of the reset)
NEXT_TELEMETRY_DISABLED=1 SKIP_ENV_VALIDATION=1 NEXT_PUBLIC_SELF_HOSTED=true NEXT_PUBLIC_APP_VERSION=$VERSION \
	NODE_OPTIONS=--max-old-space-size=4096 $P/node_modules/.bin/pnpm exec turbo run build --filter=@rallly/web || exit 1
[ -f apps/web/.next/standalone/apps/web/server.js ] || exit 1
PRISMAV=$(sed -n "s/^  prisma@\([0-9.]*\):$/\1/p" pnpm-lock.yaml | head -n 1)
[ -n "$PRISMAV" ] || exit 1
rm -rf $DIR
mkdir -p $DIR
# The prisma CLI first, in the empty directory, then the standalone output over it (its package.json is the monorepo's): as the
# runner stage of the Dockerfile
(cd $DIR && npm install --no-package-lock prisma@$PRISMAV) || exit 1
cp -a apps/web/.next/standalone/. $DIR/
cp -a apps/web/.next/static $DIR/apps/web/.next/static
cp -a apps/web/public $DIR/apps/web/public
cp -a packages/database/prisma $DIR/prisma
cp packages/database/prisma.config.ts $DIR/
cp LICENSE $DIR/
# The prerender cache of Next is written at run time (EACCES in the read-only image)
rm -rf $DIR/apps/web/.next/cache
ln -s /disk/admin/modules/rally/cache $DIR/apps/web/.next/cache
cd /home/ai/build
rm -rf /home/ai/build/$MODULE $FILE
[ -x $DIR/node_modules/.bin/prisma ] || exit 1
