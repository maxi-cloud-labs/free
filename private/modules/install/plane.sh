#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# As apps/*/Dockerfile.* without nginx nor the proxy (Apache2 routes the paths):
# - web (/) and admin (/god-mode) are static builds: $DIR/web, $DIR/god-mode
# - space (/spaces, react-router-serve) and live (/live, hocuspocus) are node servers deployed in $DIR/space, $DIR/live
# - api (/api, /auth): django under gunicorn + uvicorn workers, celery worker and beat, venv in $DIR/api/venv
# PostgreSQL, Redis (also the celery broker by AMQP_URL=redis://..., no RabbitMQ) and the S3 of the minio module for uploads
apt-get -y install build-essential libpq-dev python3-venv python3-dev redis-server
FILE=plane-${VERSION}.tar.gz
B=/home/ai/build/$MODULE
cd /home/ai/build
WGET https://github.com/makeplane/plane/archive/refs/tags/${VERSION}.tar.gz $FILE
rm -rf $B
mkdir $B
tar -xzf $FILE -C $B --strip-components=1
cd $B
P=/home/ai/build/cache/pnpm-11.10.0
[ -x $P/node_modules/.bin/pnpm ] || (cd /home/ai/build && npm install --prefix $P --no-save pnpm@11.10.0) || exit 1
PNPM=$P/node_modules/.bin/pnpm
# turbo runs the pnpm of PATH
export PATH=$P/node_modules/.bin:$PATH TURBO_TELEMETRY_DISABLED=1 NEXT_TELEMETRY_DISABLED=1 COREPACK_ENABLE_STRICT=0
CI=true $PNPM install --frozen-lockfile --prod=false || exit 1
# Same origin for everything (base paths of the Dockerfiles)
export VITE_API_BASE_URL="" VITE_API_BASE_PATH=/api VITE_ADMIN_BASE_URL="" VITE_ADMIN_BASE_PATH=/god-mode VITE_SPACE_BASE_URL="" \
	VITE_SPACE_BASE_PATH=/spaces VITE_LIVE_BASE_URL="" VITE_LIVE_BASE_PATH=/live VITE_WEB_BASE_URL="" VITE_WEB_BASE_PATH=""
NODE_OPTIONS=--max-old-space-size=4096 $PNPM turbo run build --concurrency=1 --filter=web --filter=admin --filter=space --filter=live || exit 1

rm -rf $DIR
mkdir -p $DIR
cp -a apps/web/build/client $DIR/web
cp -a apps/admin/build/client $DIR/god-mode
# hoisted: the server bundles import packages that pnpm keeps out of the top node_modules (tslib, debug)
$PNPM --filter space deploy --legacy --prod --config.node-linker=hoisted $DIR/space || exit 1
cp -a apps/space/build $DIR/space/
$PNPM --filter live deploy --legacy --prod --config.node-linker=hoisted $DIR/live || exit 1
cp -a apps/live/dist $DIR/live/
find $DIR/space/node_modules $DIR/live/node_modules \( -name esbuild -o -name tsgolint \) -type f -delete 2> /dev/null

# api: the sources without the tests, gunicorn of requirements/production.txt
mkdir -p $DIR/api
cp -a apps/api/manage.py apps/api/plane apps/api/templates apps/api/bin apps/api/requirements apps/api/requirements.txt $DIR/api/
python3 -m venv $DIR/api/venv
$DIR/api/venv/bin/pip install --no-cache-dir -r apps/api/requirements/production.txt || exit 1
$DIR/api/venv/bin/python -m compileall -q $DIR/api/plane > /dev/null
cd /home/ai/build
rm -rf $B
# The static files of django (whitenoise) are collected here, read-only at runtime (the entrypoint collects at each start)
(cd $DIR/api && DJANGO_SETTINGS_MODULE=plane.settings.production SECRET_KEY=$(openssl rand -hex 32) DATABASE_URL=postgresql://plane:plane@localhost/plane \
	REDIS_URL=redis://localhost:6379/ venv/bin/python manage.py collectstatic --noinput > /dev/null) || exit 1
# The production settings log to plane/logs (created by collectstatic above)
rm -rf $DIR/api/plane/logs
ln -sf /disk/admin/modules/plane/logs $DIR/api/plane/logs
[ -f $DIR/web/index.html ] && [ -f $DIR/god-mode/index.html ] && [ -f $DIR/space/build/server/index.js ] && [ -f $DIR/live/dist/start.mjs ] && \
	[ -x $DIR/api/venv/bin/gunicorn ] || exit 1
