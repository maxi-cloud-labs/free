#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# 1.7.0 (monorepo), as deploy/docker/unified/Dockerfile: the frontend build served by django (whitenoise, settings
# librephotos.settings.production_noproxy, SQLite database by default), ML on onnxruntime (models downloaded at runtime
# in BASE_DATA). Python 3.14 (requires-python) by uv in $DIR/python, venv $DIR/venv, backend in $DIR/app, static collected here.
# BASE_DATA, BASE_LOGS and PHOTOS in /disk/admin/modules/librephotos (environment of the service)
apt-get -y install libimage-exiftool-perl ffmpeg
B=/home/ai/build/$MODULE
rm -rf $B
cp -a /home/ai/build/cache/clone/$MODULE $B
cd $B/apps/frontend
command -v yarn > /dev/null || npm -g install yarn
yarn install --frozen-lockfile --network-timeout 1000000 || exit 1
yarn run build || exit 1

rm -rf $DIR
mkdir -p $DIR
export UV_PYTHON_INSTALL_DIR=$DIR/python UV_CACHE_DIR=/home/ai/build/cache/uv
python3 -m venv /home/ai/build/cache/uv-venv && /home/ai/build/cache/uv-venv/bin/pip install -q uv || exit 1
UV=/home/ai/build/cache/uv-venv/bin/uv
$UV python install 3.14 || exit 1
$UV venv --python 3.14 $DIR/venv || exit 1
cd $B/apps/backend
$UV pip install --python $DIR/venv/bin/python -r requirements.txt || exit 1
$UV pip install --python $DIR/venv/bin/python --no-deps -r requirements.nodeps.txt || exit 1
$UV pip install --python $DIR/venv/bin/python -r requirements.unified.txt || exit 1
rsync -a --exclude tests --exclude installer --exclude macos --exclude "*.md" ./ $DIR/app/
cp -a $B/apps/frontend/dist $DIR/app/frontend_build
cd /home/ai/build
rm -rf $B
mkdir -p /tmp/librephotos-build
(cd $DIR/app && DJANGO_SETTINGS_MODULE=librephotos.settings.production_noproxy SERVE_FRONTEND=1 BASE_DATA=/tmp/librephotos-build \
	BASE_LOGS=/tmp/librephotos-build $DIR/venv/bin/python manage.py collectstatic --no-input > /dev/null) || exit 1
rm -rf /tmp/librephotos-build
$DIR/venv/bin/python -m compileall -q $DIR/app > /dev/null
[ -f $DIR/app/static/index.html ] || [ -f $DIR/app/frontend_build/index.html ] || exit 1
[ -x $DIR/venv/bin/python ] || exit 1
