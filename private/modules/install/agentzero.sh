#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# The data-root of docker is on /disk, which isn't in the image: the image is kept as a file loaded by the reset
mkdir -p /usr/local/modules/agentzero
docker pull agent0ai/agent-zero:ready
docker save agent0ai/agent-zero:ready | zstd -T0 -q -o /usr/local/modules/agentzero/agent-zero.tar.zst -f
docker rmi agent0ai/agent-zero:ready
