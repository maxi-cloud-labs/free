#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

FILE=traefik_${VERSION}_linux_arm64.tar.gz
cd /home/ai/build
WGET https://github.com/traefik/traefik/releases/download/${VERSION}/$FILE
tar -xzf $FILE -C /usr/local/bin traefik
