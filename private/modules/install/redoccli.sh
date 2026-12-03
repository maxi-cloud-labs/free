#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

mkdir /usr/local/modules/redoc
cd /usr/local/modules/redoc
npm install redoc @redocly/cli
