#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# Community edition of packages/App/Dockerfile.tpl (stages base, community-build, community-pruned), built in place: $DIR is
# /usr/src of the image (Common, app, packages/{Common,App} links, DataSecurityModel). The app (API, workers, ingestion and the
# frontends, port 3002): `node --no-node-snapshot --require Common/Server/Utils/TsNode/PrecompiledSourceMaps.js Index.js` in
# $DIR/app (start script of package.json), migrations by Migrate.js. PostgreSQL, Redis (valkey), ClickHouse (clickhouse module).
# Not built here: probe and runner (packages/Probe, packages/Runner: monitors, separate services).
# Node 26 is the engine of the image; it runs on the node 24 of the node module
FILE=oneuptime-${VERSION}.tar.gz
B=/home/ai/build/$MODULE
cd /home/ai/build
WGET https://github.com/OneUptime/oneuptime/archive/refs/tags/${VERSION}.tar.gz $FILE
rm -rf $B
mkdir $B
tar -xzf $FILE -C $B --strip-components=1
export PLAYWRIGHT_SKIP_BROWSER_DOWNLOAD=1 PRODUCTION=true NODE_OPTIONS=--max-old-space-size=6144
rm -rf $DIR
mkdir -p $DIR/packages
cp -a $B/packages/Common $DIR/Common
cp -a $B/packages/App $DIR/app
cp -a $B/LICENSE $B/NOTICE $DIR/
# Served by the app (installers of the agents, CLI, probe and runner), as the COPY of the Dockerfile
cp -a $B/agents $DIR/agents
mkdir -p $DIR/HelmChart/Public/kubernetes-agent $DIR/HelmChart/AirGap
cp -a $B/HelmChart/Public/kubernetes-agent/troubleshoot.sh $DIR/HelmChart/Public/kubernetes-agent/
cp -a $B/HelmChart/AirGap/install.sh $DIR/HelmChart/AirGap/
for P in CLI Probe Runner; do
	mkdir -p $DIR/packages/$P
	cp -a $B/packages/$P/Install $DIR/packages/$P/
done
# ClickHouse drop-in of the bundled server: one-node cluster 'oneuptime' with an embedded Keeper (the schema is always
# Distributed over ReplicatedMergeTree), for the clickhouse module
cp -a $B/Clickhouse $DIR/clickhouse

cd $DIR/Common
npm ci --foreground-scripts || exit 1
node $B/Scripts/Docker/FetchDataSecurityModel.js --manifest Server/Utils/DataSecurity/Model/NameAddressModel.json \
	--directory $DIR/DataSecurityModel --runtime $DIR/Common/node_modules/onnxruntime-web || exit 1
node Scripts/build-mermaid-browser.js || exit 1

cd $DIR/app
npm ci --foreground-scripts || exit 1
rm -rf node_modules/aedes/examples
for F in Accounts Dashboard AdminDashboard StatusPage PublicDashboard BrowserRecorder; do
	(cd FeatureSet/$F && npm ci) || exit 1
done
npm run build-frontends:prod || exit 1
npm run build-docs-css || exit 1
# No compile-server: a whole-program tsc (8G heap, more than the boards) whose build/dist the image deletes; Precompile.js
# below writes the JavaScript file by file
ln -sfn ../Common $DIR/packages/Common
ln -sfn ../app $DIR/packages/App

# community-pruned: TypeScript compiled beside its sources, only the reachable packages
node $DIR/Common/Server/Utils/TsNode/Precompile.js --project $DIR/app/tsconfig.json --root $DIR/app --root $DIR/Common || exit 1
node $B/Scripts/Docker/PruneUnreachablePackages.js \
	--entry $DIR/app/Index.ts \
	--entry $DIR/app/Migrate.ts \
	--entry $DIR/Common/Server/Utils/ScheduledMaintenance/ExternalCalendar/ExternalCalendarExpansionWorker.cjs \
	--entry $DIR/Common/Server/Utils/DataSecurity/Model/NameAddressModelWorker.cjs \
	--entry $DIR/Common/Server/Utils/TsNode/PrecompiledSourceMaps.js \
	--entry-loader $DIR/app/Utils/EnterpriseLoader.ts \
	--entry-loader $DIR/Common/Server/Utils/ScheduledMaintenance/ExternalCalendar/ExternalCalendarExpansion.ts \
	--entry-loader $DIR/Common/Server/Utils/DataSecurity/Model/NameAddressModelThread.ts \
	--package $DIR/Common || exit 1
npm prune --omit=dev --offline --no-audit --no-fund || exit 1
rm -rf $DIR/Common/Tests $DIR/app/build $DIR/app/Tests $DIR/app/FeatureSet/BrowserRecorder/Tests $DIR/app/FeatureSet/MCP/Tests \
	$DIR/app/FeatureSet/MobileRecorder/Tests $DIR/app/FeatureSet/*/node_modules
# The sources hard-code /usr/src/... (Frontend/Index.ts, Install/Config.ts, ...): the layout of the image, linked
for D in app Common packages agents HelmChart DataSecurityModel; do
	rm -rf /usr/src/$D
	ln -s $DIR/$D /usr/src/$D
done
cd /home/ai/build
rm -rf $B
[ -f $DIR/app/Index.js ] && [ -f $DIR/app/Migrate.js ] && [ -d $DIR/DataSecurityModel ] || exit 1
