#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

apt-get -y install libvips-tools libjxl-tools resvg potrace
FILE=convertx-${VERSION}.tar.gz
cd /home/ai/build
WGET https://github.com/C4illin/ConvertX/archive/refs/tags/${VERSION}.tar.gz $FILE
# Built in /home/ai/build/$MODULE, then copied to $DIR
rm -rf /home/ai/build/$MODULE
mkdir /home/ai/build/$MODULE
tar -xzf $FILE -C /home/ai/build/$MODULE --strip-components=1
cd /home/ai/build/$MODULE
bun install --frozen-lockfile
bun run build
# Runtime dependencies only
rm -rf node_modules
bun install --production --frozen-lockfile
# Port 3000 is taken (invidious): listen on 127.0.0.1:8150. data/ (sqlite, uploads, output) lives in /disk
sed -i -e 's|^app.listen(3000);|app.listen({ hostname: "127.0.0.1", port: 8150 });|' src/index.tsx
rm -rf data
ln -sf /disk/admin/modules/convertx data
rm -rf $DIR
rsync -a --exclude .git /home/ai/build/$MODULE/ $DIR/
