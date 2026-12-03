#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# The release binary only: the configuration (config.json + registry) is made by the reset script
FILE=stalwart-aarch64-unknown-linux-gnu-${VERSION}.tar.gz
cd /home/ai/build
WGET https://github.com/stalwartlabs/stalwart/releases/download/${VERSION}/stalwart-aarch64-unknown-linux-gnu.tar.gz $FILE
rm -rf /home/ai/build/$MODULE
mkdir /home/ai/build/$MODULE
tar -xzf $FILE -C /home/ai/build/$MODULE
install -m 755 /home/ai/build/$MODULE/stalwart /usr/local/bin/stalwart
rm -rf /home/ai/build/$MODULE
