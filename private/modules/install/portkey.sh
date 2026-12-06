#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# The folder first: without it npm installed into the cwd (/home/ai: its package-lock.json then made next take /home/ai as the
# tracing root of the other modules)
rm -rf $DIR
mkdir -p $DIR
cd $DIR || exit 1
npm install @portkey-ai/gateway || exit 1
