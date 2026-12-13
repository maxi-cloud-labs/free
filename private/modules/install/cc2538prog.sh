#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cd /home/ai/build/cache/clone/cc2538prog
make
cp cc2538-prog /usr/local/bin/
