#!/bin/sh

MODULE=$(basename "$0" .sh)
VERSION=$(jq -r .version "$(dirname "$0")/../$MODULE.json")
echo "Installing $MODULE $VERSION"
DIR=/usr/local/modules/$MODULE

cd /usr/local/modules/microbin
sync
echo 3 > /proc/sys/vm/drop_caches
cargo build --release
cp target/release/microbin /usr/local/bin/
rm -rf /usr/local/modules/microbin/target/
