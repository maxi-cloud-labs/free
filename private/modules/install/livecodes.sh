#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cd /home/ai/build
wget -nv https://github.com/live-codes/livecodes/releases/download/v49/livecodes-v49.tar.gz
mkdir /usr/local/modules/livecodes
tar -xpf livecodes-v49.tar.gz -C /usr/local/modules/livecodes --strip-components=1
