#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# The hub only: the agent of each monitored system is installed there
FILE=beszel_linux_arm64-${VERSION}.tar.gz
cd /home/ai/build
WGET https://github.com/henrygd/beszel/releases/download/${VERSION}/beszel_linux_arm64.tar.gz $FILE
tar -xzf $FILE -C /usr/local/bin beszel
