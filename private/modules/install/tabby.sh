#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

apt-get -y install protobuf-compiler libopenblas-dev graphviz
# llama.cpp is a submodule (crates/llama-cpp-server/llama.cpp, commit of the tabby tag): its own clone, copied there
CLONE ggml-org/llama.cpp 952a47f455fbd92e2659b98b9b6317a2dafeb532 tabbyllamacpp || exit 1
cd /home/ai/build/cache/clone/tabby
rsync -a --delete /home/ai/build/cache/clone/tabbyllamacpp/ crates/llama-cpp-server/llama.cpp/
sync
echo 3 > /proc/sys/vm/drop_caches
# metrics 0.22.3 doesn't build with rust >= 1.83 (E0521)
cargo update -p metrics --precise 0.22.4
cargo build --release
RET=$?
if [ $RET = 0 ]; then
	echo "**CLEANING**"
	cp target/release/llama-server /usr/local/bin
	cp target/release/tabby /usr/local/bin
fi
sync
echo 3 > /proc/sys/vm/drop_caches
