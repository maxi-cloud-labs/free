#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cd /home/ai/build/cache/clone/minio
# The Makefile and buildscripts/gen-ldflags.go read the version from git (the clone cache has no .git): a repository with one
# empty commit at the release date
if [ ! -d .git ]; then
	D=$(echo "$VERSION" | sed 's/^RELEASE\.\(.*\)T\(..\)-\(..\)-\(..\)Z$/\1T\2:\3:\4Z/')
	git init -q
	GIT_AUTHOR_DATE=$D GIT_COMMITTER_DATE=$D git -c user.name=build -c user.email=build@localhost commit -q --allow-empty -m "$VERSION"
fi
make
cp minio /usr/local/bin/
