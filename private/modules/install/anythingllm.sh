#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

FILE=anythingllm-${VERSION}.tar.gz
cd /home/ai/build
WGET https://github.com/Mintplex-Labs/anything-llm/archive/refs/tags/${VERSION}.tar.gz $FILE
# Built in /home/ai/build/$MODULE, then copied to $DIR
rm -rf /home/ai/build/$MODULE
mkdir /home/ai/build/$MODULE
tar -xzf $FILE -C /home/ai/build/$MODULE --strip-components=1
cd /home/ai/build/$MODULE
# Only listen on 127.0.0.1 (server and document collector)
sed -i -e 's|\.listen(port, async () => {|.listen(port, "127.0.0.1", async () => {|' server/utils/boot/index.js
sed -i -e 's|\.listen(COLLECTOR_PORT, async () => {|.listen(COLLECTOR_PORT, "127.0.0.1", async () => {|' collector/index.js
echo 'VITE_API_BASE="/api"' > frontend/.env
cd frontend
yarn install --frozen-lockfile
yarn build
cd ..
cp -a frontend/dist server/public
rm -rf frontend/node_modules
cd collector
yarn install --production --frozen-lockfile
cd ../server
yarn install --production --frozen-lockfile
npx prisma generate --schema=./prisma/schema.prisma
# server/.env (written by AnythingLLM itself) and server/storage (the sqlite database is file:../storage/anythingllm.db) live in /disk
ln -sf /disk/admin/modules/anythingllm/env .env
rm -rf storage
ln -sf /disk/admin/modules/anythingllm/storage storage
rm -rf $DIR
rsync -a --exclude .git /home/ai/build/$MODULE/ $DIR/
