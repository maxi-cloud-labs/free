#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# The tag has a "+" which is encoded in the release URL
FILE=k3s-arm64-${VERSION}
cd /home/ai/build
WGET https://github.com/k3s-io/k3s/releases/download/$(echo $VERSION | sed 's/+/%2B/')/k3s-arm64 $FILE
install -m 755 $FILE /usr/local/bin/k3s
