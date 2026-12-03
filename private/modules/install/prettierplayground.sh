#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cd /usr/local/modules/prettier
yarn build:website
