#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

FILE=local-ai-${VERSION}-linux-arm64
cd /home/ai/build
WGET https://github.com/mudler/LocalAI/releases/download/${VERSION}/$FILE
mkdir -p $DIR
install -m 755 $FILE $DIR/local-ai
