#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cd /home/ai/build/cache/clone/grav
composer -n install --no-dev
bin/grav install
rm -rf $DIR
mkdir -p $DIR
rsync -a --exclude .git ./ $DIR/
# Writable folders live in /disk/admin/modules/grav, seeded by reset/grav.sh
cd $DIR
mv user user.bak
for D in user assets backup cache images logs tmp; do
	rm -rf $D
	ln -sf /disk/admin/modules/grav/$D
done
