#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# Same repository as prettier: only the static build of the website is kept
cd /home/ai/build/cache/clone/prettierplayground
yes | yarn install
# build-website.js reads the branch and commit with git: a temporary repository with an empty commit if needed
if [ ! -d .git ]; then
	git init -q
	git -c user.name=build -c user.email=build@localhost commit -q --allow-empty -m build
fi
yarn build:website
RET=$?
if [ $RET = 0 ]; then
	echo "**CLEANING**"
	rm -rf $DIR
	cp -a website/build $DIR
fi
