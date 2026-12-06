#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# As docker/docker-compose.yaml without the optional services (agent_backend/local_sandbox: AGENT_BACKEND_BASE_URL unset,
# ssrf_proxy, nginx: Apache2 routes /console/api, /api, /v1, /files to the api, the rest to web):
# - api, worker and beat: one uv venv ($DIR/api/.venv, python 3.13 of Debian), dify-agent installed in it (--no-editable)
# - web: the next standalone in $DIR/web (EXPERIMENTAL_ENABLE_VINEXT=false of the image)
# - plugin daemon (local runtime: plugins in venvs by uv, $DIR/plugin/venv with dify_plugin as interpreter): $DIR/bin/plugin-daemon
# - sandbox of the code nodes (seccomp): $DIR/sandbox (main, env, python.so/nodejs.so)
# PostgreSQL (pgvector as the vector store), Redis. Storage, plugins and logs in /disk/admin/modules/dify
PLUGIN_DAEMON=0.6.14
SANDBOX=0.2.15
apt-get -y install build-essential libmpfr-dev libmpc-dev libseccomp-dev postgresql-17-pgvector redis-server
[ -x /usr/local/bin/go ] || "$(dirname "$0")/golang.sh" || exit 1
FILE=dify-${VERSION}.tar.gz
B=/home/ai/build/$MODULE
cd /home/ai/build
WGET https://github.com/langgenius/dify/archive/refs/tags/${VERSION}.tar.gz $FILE
rm -rf $B
mkdir $B
tar -xzf $FILE -C $B --strip-components=1
export UV_CACHE_DIR=/home/ai/build/cache/uv GOPATH=/home/ai/build/cache/go GOFLAGS=-modcacherw
python3 -m venv /home/ai/build/cache/uv-venv && /home/ai/build/cache/uv-venv/bin/pip install -q uv || exit 1
UV=/home/ai/build/cache/uv-venv/bin/uv

# web
cd $B
P=/home/ai/build/cache/pnpm-12.16.1
[ -x $P/node_modules/.bin/pnpm ] || (cd /home/ai/build && npm install --prefix $P --no-save pnpm@12.16.1) || exit 1
PNPM=$P/node_modules/.bin/pnpm
export PATH=$P/node_modules/.bin:$PATH NEXT_TELEMETRY_DISABLED=1
$PNPM install --frozen-lockfile --ignore-scripts || exit 1
(cd web && pnpm_config_verify_deps_before_run=false NODE_OPTIONS=--max-old-space-size=4096 $PNPM build) || exit 1
rm -rf $DIR
mkdir -p $DIR/web/web/.next $DIR/bin
cp -a web/.next/standalone/. $DIR/web/
cp -a web/.next/static $DIR/web/web/.next/
cp -a web/public $DIR/web/web/
cp -a web/docker/entrypoint.sh $DIR/web/entrypoint.sh
# Run by the service: the NEXT_PUBLIC_* of the environment, then the server of this layout (/app/targets/next of the image)
sed -i "s|exec node /app/targets/next/web/server.js|exec node $DIR/web/web/server.js|; s|exec node /app/targets/vinext/server.js|exit 1|" $DIR/web/entrypoint.sh
find $DIR/web -type f -name '*.nft.json' -delete

# api: the venv built at its final path (uv writes absolute paths in it)
rsync -a --exclude tests --exclude .venv api/ $DIR/api/
rsync -a --exclude tests dify-agent/ $DIR/dify-agent/
(cd $DIR/api && UV_PROJECT_ENVIRONMENT=$DIR/api/.venv $UV sync --frozen --no-dev --no-editable) || exit 1
rm -rf $DIR/dify-agent
$DIR/api/.venv/bin/python -m compileall -q $DIR/api > /dev/null

# plugin daemon and the interpreter of its local runtime
cd /home/ai/build
rm -rf $B-plugin $B-sandbox
CLONE langgenius/dify-plugin-daemon $PLUGIN_DAEMON dify-plugin-daemon || exit 1
cp -a /home/ai/build/cache/clone/dify-plugin-daemon $B-plugin
(cd $B-plugin && /usr/local/bin/go build -trimpath -ldflags "-s -w -X 'github.com/langgenius/dify-plugin-daemon/pkg/manifest.VersionX=$PLUGIN_DAEMON'" \
	-o $DIR/bin/plugin-daemon cmd/server/main.go) || exit 1
# Its database migrations (CMD of docker/local.dockerfile: commandline migrate, then the server)
(cd $B-plugin && /usr/local/bin/go build -trimpath -ldflags "-s -w" -o $DIR/bin/plugin-commandline ./cmd/commandline/) || exit 1
$UV venv --python /usr/bin/python3 $DIR/plugin/venv || exit 1
$UV pip install --python $DIR/plugin/venv/bin/python dify_plugin uv || exit 1
TIKTOKEN_CACHE_DIR=$DIR/plugin/tiktoken $DIR/plugin/venv/bin/python -c "import tiktoken; [tiktoken.get_encoding(e) for e in ['o200k_base', 'cl100k_base', 'p50k_base', 'r50k_base', 'p50k_edit', 'gpt2']]" || exit 1

# sandbox (build/build_arm64.sh)
CLONE langgenius/dify-sandbox $SANDBOX dify-sandbox || exit 1
cp -a /home/ai/build/cache/clone/dify-sandbox $B-sandbox
cd $B-sandbox
CGO_ENABLED=1 /usr/local/bin/go build -o internal/core/runner/python/python.so -buildmode=c-shared -ldflags="-s -w" cmd/lib/python/main.go || exit 1
CGO_ENABLED=1 /usr/local/bin/go build -o internal/core/runner/nodejs/nodejs.so -buildmode=c-shared -ldflags="-s -w" cmd/lib/nodejs/main.go || exit 1
/usr/local/bin/go build -o main -ldflags="-s -w" cmd/server/main.go || exit 1
/usr/local/bin/go build -o env -ldflags="-s -w" cmd/dependencies/init.go || exit 1
mkdir -p $DIR/sandbox/conf
cp -a main env $DIR/sandbox/
cp -a conf/config.yaml $DIR/sandbox/conf/config.yaml.default
cp -a dependencies $DIR/sandbox/
cd /home/ai/build
rm -rf $B $B-plugin $B-sandbox
ln -sf /disk/admin/modules/dify/storage $DIR/api/storage
ln -sf /disk/admin/modules/dify/sandbox.yaml $DIR/sandbox/conf/config.yaml
# app.log written in ./logs whatever log_path
ln -sf /disk/admin/modules/dify/sandbox-logs $DIR/sandbox/logs
[ -f $DIR/web/web/server.js ] && [ -x $DIR/api/.venv/bin/gunicorn ] && [ -x $DIR/bin/plugin-daemon ] && [ -x $DIR/sandbox/main ] || exit 1
