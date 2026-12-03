#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cd /home/ai/build/cache/clone/microbin
sync
echo 3 > /proc/sys/vm/drop_caches
cargo build --release
cp target/release/microbin /usr/local/bin/
