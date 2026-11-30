#!/bin/sh

MODULE=$(basename "$0" .sh)
VERSION=$(jq -r .version "$(dirname "$0")/../$MODULE.json")
echo "Installing $MODULE $VERSION"
DIR=/usr/local/modules/$MODULE

mkdir /etc/rpi/swap.conf.d/
cat > /etc/rpi/swap.conf.d/zram-custom.conf << EOF
[Main]
Mechanism=zram

[Zram]
RamMultiplier=1
MaxSizeMiB=4096
EOF
