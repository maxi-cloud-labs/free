#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

V=${VERSION#v}
FILE=mattermost-${V}-linux-arm64.tar.gz
cd /home/ai/build
WGET https://releases.mattermost.com/${V}/$FILE
rm -rf $DIR
mkdir $DIR
tar -xzf $FILE -C $DIR --strip-components=1
# config, data, logs and plugins live in /disk/admin/modules/mattermost, seeded by reset/mattermost.sh
cd $DIR
mv config config.bak
rm -rf logs data plugins client/plugins
ln -sf /disk/admin/modules/mattermost/config
ln -sf /disk/admin/modules/mattermost/data
ln -sf /disk/admin/modules/mattermost/logs
ln -sf /disk/admin/modules/mattermost/plugins
ln -sf /disk/admin/modules/mattermost/clientplugins client/plugins
