#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cd /home/ai/build/cache/clone/excalidraw
# node 24 is outside the engines range (18-22) of every workspace: ignore it for all yarn commands
echo "ignore-engines true" > .yarnrc
yes | yarn install
NODE_OPTIONS="--max-old-space-size=4096" yarn build
RET=$?
if [ $RET = 0 ]; then
	echo "**CLEANING**"
	rm -rf $DIR
	cp -a excalidraw-app/build $DIR
fi
