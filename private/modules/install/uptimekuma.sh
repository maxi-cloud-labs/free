#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# Source of the server and the prebuilt frontend (dist) of the release
FILE=uptime-kuma-${VERSION}.tar.gz
DIST=uptime-kuma-dist-${VERSION}.tar.gz
cd /home/ai/build
WGET https://github.com/louislam/uptime-kuma/archive/refs/tags/${VERSION}.tar.gz $FILE
WGET https://github.com/louislam/uptime-kuma/releases/download/${VERSION}/dist.tar.gz $DIST
rm -rf $DIR
mkdir $DIR
tar -xzf $FILE -C $DIR --strip-components=1
tar -xzf $DIST -C $DIR
cd $DIR
npm ci --omit=dev
