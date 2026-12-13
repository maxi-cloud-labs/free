#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# v1.0.0: the server is in go (cgo: the C++ tokenizer, onnxruntime, pdfium, office/pdf oxide that build.sh downloads into
# $HOME/ragflow-native-libs). As the Dockerfile, in $DIR laid out as /ragflow of the image: bin/ragflow_server (modes --migrate,
# --admin, --api, --syncer, --ingestor), conf/, templates, internal/rag/res/deepdoc (InfiniFlow/deepdoc models of HF), deps/
# (cl100k_base.tiktoken, tokenizer assets), web/dist (static, Apache2 for the nginx of docker/nginx). /usr/share/infinity/resource
# (rag, opencc, wordnet of infiniflow/resource, path of the server) → $DIR/resource.
# Services: MySQL (mysql module), Elasticsearch 8.11.3 (doc engine, tarball in $DIR/elasticsearch, data on /disk), the S3 of the
# minio module, Redis (as kvrocks), nats-server (message queue of the ingestor)
ES=8.11.3
apt-get -y install build-essential cmake pkg-config git lld libsimde-dev libpcre2-dev redis-server nats-server fonts-noto-cjk fonts-dejavu fontconfig python3-venv
[ -x /usr/local/bin/go ] || "$(dirname "$0")/golang.sh" || exit 1
FILE=ragflow-${VERSION}.tar.gz
B=/home/ai/build/$MODULE
cd /home/ai/build
WGET https://github.com/infiniflow/ragflow/archive/refs/tags/${VERSION}.tar.gz $FILE
WGET https://artifacts.elastic.co/downloads/elasticsearch/elasticsearch-${ES}-linux-aarch64.tar.gz
rm -rf $B
mkdir $B
tar -xzf $FILE -C $B --strip-components=1
export GOPATH=/home/ai/build/cache/go GOFLAGS=-modcacherw GOMODCACHE=/home/ai/build/cache/go/pkg/mod GOCACHE=/home/ai/build/cache/go-build
export PATH=/usr/local/go/bin:$PATH HOME=/home/ai/build/cache/ragflow-home
mkdir -p $HOME
# CMake >= 4.0 (CMakeLists.txt; Debian has 3.31) and the python modules of download_dev_deps.py from a build venv
H=/home/ai/build/cache/ragflow-venv
[ -x $H/bin/pip ] || python3 -m venv $H || exit 1
$H/bin/pip install -q "cmake>=4" huggingface_hub requests || exit 1
export PATH=$H/bin:$PATH

# server: tools/scripts/download_dev_deps.py fetches the native static libraries (~/ragflow-native-libs) and the runtime
# resources (deps/cl100k_base.tiktoken, deps/huggingface.co tokenizer assets, internal/rag/res/deepdoc models)
cd $B
git config --global safe.directory "*"
export HF_HOME=/home/ai/build/cache/huggingface
$H/bin/python tools/scripts/download_dev_deps.py || exit 1
bash build.sh --cpp || exit 1
bash build.sh --go || exit 1

# web
cd $B/web
NODE_OPTIONS=--max-old-space-size=6144 npm install || exit 1
NODE_OPTIONS=--max-old-space-size=6144 VITE_BUILD_SOURCEMAP=false VITE_MINIFY=esbuild npm run build || exit 1

rm -rf $DIR
mkdir -p $DIR/bin $DIR/internal/agent $DIR/internal/ingestion/knowledge_compile $DIR/internal/rag/res/deepdoc $DIR/deps $DIR/web $DIR/docker
cd $B
cp -a bin/ragflow_server $DIR/bin/
[ -f bin/ragflow-cli ] && cp -a bin/ragflow-cli $DIR/bin/
cp -a conf $DIR/
# Rendered from docker/service_conf.yaml.template by the reset (read from conf/ of the working directory, $DIR)
ln -sf /disk/admin/modules/ragflow/service_conf.yaml $DIR/conf/service_conf.yaml
cp -a internal/agent/templates $DIR/internal/agent/
cp -a internal/ingestion/knowledge_compile/templates $DIR/internal/ingestion/knowledge_compile/
cp -a web/dist $DIR/web/
echo $VERSION > $DIR/VERSION
cp -a docker/service_conf.yaml.template docker/entrypoint.sh docker/nginx $DIR/docker/
# res: ner.json, synonym.json and deepdoc/ (models of download_dev_deps.py)
cp -a internal/rag/res/. $DIR/internal/rag/res/
for F in deps/cl100k_base.tiktoken deps/huggingface.co; do
	[ -e $F ] && cp -a $F $DIR/deps/
done
find $DIR/deps $DIR/internal/rag/res/deepdoc -name .cache -prune -exec rm -rf {} +
# the layout variants all use layout.ort (Dockerfile)
for L in layout.laws.ort layout.manual.ort layout.paper.ort; do
	[ -e $DIR/internal/rag/res/deepdoc/$L ] || ln -s layout.ort $DIR/internal/rag/res/deepdoc/$L
done
[ -s $DIR/deps/cl100k_base.tiktoken ] || exit 1
# the tiktoken file is downloaded 600: the server (admin) must read it
chmod -R a+rX $DIR/deps

# dictionaries of the tokenizer
CLONE infiniflow/resource HEAD ragflow-resource || exit 1
mkdir -p $DIR/resource
for D in rag opencc wordnet; do
	cp -a /home/ai/build/cache/clone/ragflow-resource/$D $DIR/resource/
done
mkdir -p /usr/share/infinity
rm -rf /usr/share/infinity/resource
ln -sf $DIR/resource /usr/share/infinity/resource

# elasticsearch (bundled JDK); config, data and logs set by the reset (ES_PATH_CONF, path.data, path.logs on /disk)
mkdir -p $DIR/elasticsearch
tar -xzf /home/ai/build/elasticsearch-${ES}-linux-aarch64.tar.gz -C $DIR/elasticsearch --strip-components=1 || exit 1
mv $DIR/elasticsearch/config $DIR/elasticsearch/config.default
# the tarball has directories only its owner can read; elasticsearch refuses to run as root (service user of the reset).
# jvm.options writes logs/gc.log and hs_err relative to $DIR/elasticsearch: absolute paths on /disk in the reset
chown -R root:root $DIR/elasticsearch
chmod -R go+rX $DIR/elasticsearch
# the apt nats-server runs without JetStream on 4222: ragflow starts its own (nats-server -js, store on /disk)
systemctl disable --now nats-server
cd /home/ai/build
rm -rf $B
[ -x $DIR/bin/ragflow_server ] && [ -f $DIR/web/dist/index.html ] && [ -f $DIR/internal/rag/res/deepdoc/layout.ort ] && [ -x $DIR/elasticsearch/bin/elasticsearch ] || exit 1
