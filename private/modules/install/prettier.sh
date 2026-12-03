#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cd /usr/local/modules/prettier
yes | yarn install
npm link
