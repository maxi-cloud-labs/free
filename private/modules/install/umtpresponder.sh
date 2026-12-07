#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# The clone of install.sh is in the build cache
cd /home/ai/build/cache/clone/umtpresponder || exit 1
make || exit 1
cp umtprd /usr/local/bin
