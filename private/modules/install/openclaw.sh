#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

mkdir /usr/local/modules/openclaw
cd /usr/local/modules/openclaw
npm install openclaw
