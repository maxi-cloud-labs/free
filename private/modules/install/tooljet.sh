#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# As docker/ce-production.Dockerfile of the project: plugins, frontend and server built with npm, the server serves the frontend.
# The ToolJet database goes through PostgREST (release binary). No oracle instant client (x86_64 only).
FILE=tooljet-${VERSION}.tar.gz
PGRST=v12.2.12
B=/home/ai/build/$MODULE
cd /home/ai/build
WGET https://github.com/ToolJet/ToolJet/archive/refs/tags/${VERSION}.tar.gz $FILE
WGET https://github.com/PostgREST/postgrest/releases/download/${PGRST}/postgrest-${PGRST}-ubuntu-aarch64.tar.xz
rm -rf $B
mkdir $B
tar -xzf $FILE -C $B --strip-components=1
apt-get -y install build-essential freetds-dev libaio1t64 libxml2
cd $B
export NODE_OPTIONS=--max-old-space-size=6144
# The server pins node 22.23.4 / npm 10.9.9 (engine-strict in its .npmrc): built with the node 24 of the image
export npm_config_engine_strict=false
# The IBM Db2 driver (ibm_db) has no linux arm64 build: the plugin is left out (the entries are generated from packages/)
sed -i '/@tooljet-plugins\/ibmdb/d' plugins/package.json
mv plugins/packages/ibmdb ibmdb.unused
npm --prefix plugins install || exit 1
NODE_ENV=production npm --prefix plugins run build || exit 1
npm --prefix plugins prune --production
npm --prefix frontend install || exit 1
npm --prefix frontend run build --production || exit 1
# isolated-vm 5 doesn't build with the V8 of node 24 (v8::CopyablePersistentTraits removed): 6.x is the line for node >= 22
sed -i 's/"isolated-vm": "^5[^"]*"/"isolated-vm": "^6.2.0"/' server/package.json
grep -q '"isolated-vm": "^6.2.0"' server/package.json || exit 1
# isolated-vm compiles as C++17, the headers of node 24 need C++20 ("'concept' does not name a type"); CXXFLAGS comes after its flags
CXXFLAGS=-std=gnu++20 npm --prefix server install || exit 1
node server/scripts/compress-templates.js || exit 1
NODE_ENV=production npx -y -p @nestjs/cli -p copyfiles npm --prefix server run build || exit 1
NODE_ENV=production npm --prefix server prune --production

rm -rf $DIR
mkdir -p $DIR/plugins/packages $DIR/frontend $DIR/server $DIR/bin
cp -a package.json $DIR/
cp -a plugins/dist plugins/client.js plugins/node_modules plugins/package.json $DIR/plugins/
cp -a plugins/packages/common $DIR/plugins/packages/
cp -a frontend/build $DIR/frontend/
# The server replaces __REPLACE_SUB_PATH__ in the built frontend at each boot (bootstrap.helper.js), which it can't write in
# the image: done here for no SUB_PATH (as it does: "/" in index.html, "" in the runtime and main scripts)
B=$DIR/frontend/build
sed -i 's#__REPLACE_SUB_PATH__/api#/api#g; s#__REPLACE_SUB_PATH__#/#g' $B/index.html
for F in $(ls $B | grep -E '^(runtime|main)(\.[a-f0-9]+)?\.js$'); do
	sed -i 's#__REPLACE_SUB_PATH__/api#/api#g; s#__REPLACE_SUB_PATH__##g' "$B/$F"
done
cp -a server/package.json server/.version server/node_modules server/templates server/scripts server/dist $DIR/server/
cd $DIR
npm install --no-save dotenv@10.0.0 joi@17.4.1 || exit 1
tar -xJf /home/ai/build/postgrest-${PGRST}-ubuntu-aarch64.tar.xz -C $DIR/bin
