#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# As the Dockerfile of the project: the fastify server (dist + node_modules + prisma) and the Next.js standalone web
FILE=palmr-${VERSION}.tar.gz
cd /home/ai/build
WGET https://github.com/kyantech/Palmr/archive/refs/tags/${VERSION}.tar.gz $FILE
rm -rf /home/ai/build/$MODULE
mkdir /home/ai/build/$MODULE
tar -xzf $FILE -C /home/ai/build/$MODULE --strip-components=1
cd /home/ai/build/$MODULE/apps/server
# The server listens on 0.0.0.0:3333: localhost and the port of the env
sed -i -e 's/port: 3333,/port: Number(process.env.PORT || 3333),/' -e 's/host: "0.0.0.0",/host: "127.0.0.1",/' src/server.ts
pnpm install --frozen-lockfile
npx prisma generate
pnpm build || exit 1
cd ../web
pnpm install --frozen-lockfile
NEXT_TELEMETRY_DISABLED=1 NODE_ENV=production pnpm run build || exit 1
rm -rf $DIR
mkdir -p $DIR/server $DIR/infra
cd ../server
cp -a dist node_modules prisma package.json $DIR/server/
cp -a ../../infra/configs.json ../../infra/providers.json ../../infra/check-missing.js $DIR/infra/
cd ../web
cp -a .next/standalone $DIR/web
cp -a public $DIR/web/
cp -a .next/static $DIR/web/.next/
