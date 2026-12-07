#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# --force: the corepack shim of /usr/local/bin/pnpm (corepack enable of an earlier module) is replaced
npm -g install --force pnpm || exit 1
