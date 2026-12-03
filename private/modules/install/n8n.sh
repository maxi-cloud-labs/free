#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

mkdir /usr/local/modules/n8n
cd /usr/local/modules/n8n
npm init -y
npm install n8n
