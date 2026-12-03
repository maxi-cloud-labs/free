#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cd /home/ai/build
wget -nv https://github.com/qdrant/qdrant/releases/download/v1.20.3/qdrant-aarch64-unknown-linux-musl.tar.gz
tar -xpf qdrant-aarch64-unknown-linux-musl.tar.gz
chmod a+x qdrant
mv qdrant /usr/local/bin/qdrant
