#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cd /home/ai/build/cache/clone/newapi
cd web
bun install
sync
echo 3 > /proc/sys/vm/drop_caches
NODE_OPTIONS="--max-old-space-size=4096" bun run build
sync
echo 3 > /proc/sys/vm/drop_caches
cd ..
go build -o /usr/local/bin/newapi
