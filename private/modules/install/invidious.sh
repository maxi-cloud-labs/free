#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

apt-get -y install fonts-open-sans libevent-dev libevent-extra-2.1-7t64 libevent-openssl-2.1-7t64 libreadline-dev librsvg2-bin libyaml-dev
cd /home/ai/build/cache/clone/invidious
# src/invidious.cr reads the commit and its date with git at compile time (the clone has no .git): a one-commit repository
[ -d .git ] || { git init -q && git add -A && git -c user.name=maxi -c user.email=maxi@localhost commit -q -m "$VERSION"; }
sync
echo 3 > /proc/sys/vm/drop_caches
make
# The binary and what it reads from its working directory
rm -rf $DIR
mkdir -p $DIR/invidious-companion
cp -a invidious assets locales config $DIR/
ln -sf /disk/admin/modules/invidious/config.yml $DIR/config/
mkdir -p /var/log/invidious/

# invidious-companion isn't a module: its clone is cached next to the clone modules
# Follows YouTube (YouTube.js): a pin months old gets 403 on the PO token validation ("Companion is starting...")
CLONE iv-org/invidious-companion 2476628b
cd /home/ai/build/cache/clone/invidious-companion
deno task compile
cp invidious_companion $DIR/invidious-companion/
