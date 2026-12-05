#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# As backend/Dockerfile and web/Dockerfile, for the "Onyx Lite" deployment (docker-compose.onyx-lite.yml: PostgreSQL only,
# DISABLE_VECTOR_DB=true, caching/auth/files in PostgreSQL; no OpenSearch, Redis, model servers nor background workers, so
# chat, tools, uploads and projects work but not the connectors/RAG search):
# - backend in $DIR/backend (alembic upgrade head, uvicorn onyx.main:app), venv $DIR/venv (python 3.13 of Debian,
#   requirements/default.txt + ee.txt hashed), tokenizers and tiktoken prefetched in $DIR/cache (HF_HOME, TIKTOKEN_CACHE_DIR)
# - web: next standalone in $DIR/web, its rewrites baked to the backend on 127.0.0.1:8206 (INTERNAL_URL)
apt-get -y install build-essential cmake pkg-config libxmlsec1-dev libjemalloc2
FILE=onyx-${VERSION}.tar.gz
B=/home/ai/build/$MODULE
cd /home/ai/build
WGET https://github.com/onyx-dot-app/onyx/archive/refs/tags/${VERSION}.tar.gz $FILE
rm -rf $B
mkdir $B
tar -xzf $FILE -C $B --strip-components=1
export UV_CACHE_DIR=/home/ai/build/cache/uv
python3 -m venv /home/ai/build/cache/uv-venv && /home/ai/build/cache/uv-venv/bin/pip install -q uv || exit 1
UV=/home/ai/build/cache/uv-venv/bin/uv

# web
cd $B/web
command -v bun > /dev/null || npm -g install bun
bun install --frozen-lockfile || exit 1
node tools/prepare-pdf-assets.cjs || exit 1
INTERNAL_URL=http://127.0.0.1:8206 NEXT_PRIVATE_STANDALONE=true NEXT_TELEMETRY_DISABLED=1 NODE_OPTIONS=--max-old-space-size=6144 npx next build || exit 1
rm -rf $DIR
mkdir -p $DIR/web/.next
cp -a .next/standalone/. $DIR/web/
cp -a .next/static $DIR/web/.next/
cp -a public $DIR/web/
find $DIR/web -type f -name '*.nft.json' -delete

# backend
cd $B/backend
$UV venv --python /usr/bin/python3 $DIR/venv || exit 1
# --no-config: the [tool.uv] overrides of the repository pyproject.toml change pinned versions (the image installs from /tmp)
$UV pip install --no-config --python $DIR/venv/bin/python --no-deps --require-hashes -r requirements/default.txt -r requirements/ee.txt || exit 1
rm -f $DIR/venv/lib/python3.13/site-packages/tornado/test/test.key
mkdir -p $DIR/backend
cp -a ee onyx shared_configs alembic alembic_tenants alembic.ini static keys assets $DIR/backend/
mkdir -p $DIR/backend/scripts
cp -a scripts/debugging scripts/reencrypt_secrets.py scripts/rotate_llm_provider_keys.py $DIR/backend/scripts/
export HF_HOME=$DIR/cache/huggingface TIKTOKEN_CACHE_DIR=$DIR/cache/tiktoken
$DIR/venv/bin/python -c "from tokenizers import Tokenizer; Tokenizer.from_pretrained('nomic-ai/nomic-embed-text-v1')" || exit 1
$DIR/venv/bin/python -c "from tokenizers import Tokenizer; Tokenizer.from_pretrained('ibm-granite/granite-embedding-97m-multilingual-r2', revision='835ad14087e140460703cf0fae09f97d469d65c2')" || exit 1
$DIR/venv/bin/python -c "import tiktoken; tiktoken.get_encoding('cl100k_base')" || exit 1
$DIR/venv/bin/python -m compileall -q $DIR/backend > /dev/null
cd /home/ai/build
rm -rf $B
[ -f $DIR/web/server.js ] && [ -x $DIR/venv/bin/uvicorn ] && [ -x $DIR/venv/bin/alembic ] || exit 1
