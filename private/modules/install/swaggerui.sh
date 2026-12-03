#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

mkdir /usr/local/modules/swaggerui
cd /usr/local/modules/swaggerui
npm install swagger-ui-dist
