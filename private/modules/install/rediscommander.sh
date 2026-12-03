#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

mkdir /usr/local/modules/rediscommander
cd /usr/local/modules/rediscommander
npm install redis-commander
