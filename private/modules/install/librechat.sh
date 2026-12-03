#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cd /home/ai/build/cache/clone/librechat
npm install
npm install @smithy/signature-v4 @smithy/eventstream-codec
sync
echo 3 > /proc/sys/vm/drop_caches
npm run frontend
RET=$?
if [ $RET = 0 ]; then
	echo "**CLEANING**"
	npm prune --production
fi
sync
echo 3 > /proc/sys/vm/drop_caches
rm -rf $DIR
mkdir -p $DIR
rsync -a --exclude .git --exclude tests --exclude e2e ./ $DIR/
cd $DIR
ln -sf /disk/admin/modules/librechat/.env
ln -sf /disk/admin/modules/librechat/logs
ln -sf /disk/admin/modules/librechat/librechat.yaml
ln -sf /disk/admin/modules/librechat/logs api/
