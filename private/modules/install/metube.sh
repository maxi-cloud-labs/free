#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cd /home/ai/build/cache/clone/metube/ui
pnpm install --frozen-lockfile
yes no | pnpm exec ng build --configuration production
# app/ and the built ui (ui/dist), with the venv in $DIR (a venv can't be moved)
rm -rf $DIR
mkdir -p $DIR/ui
cd /home/ai/build/cache/clone/metube
rsync -a app $DIR/
rsync -a ui/dist $DIR/ui/
/home/ai/rootfs/usr/local/modules/_core_/pip.sh -f $DIR/penv -s
$DIR/penv/bin/pip install aiohttp yt_dlp mutagen curl-cffi watchfiles python-socketio
mkdir -p /disk/admin/modules/metube
