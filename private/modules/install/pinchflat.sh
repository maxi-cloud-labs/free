#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

apt-get -y install elixir erlang-dev erlang-nox
cd /home/ai/build/cache/clone/pinchflat
export MIX_ENV=prod
mix deps.get
yes | yarn --cwd assets install
mix assets.deploy
mix compile
mix release --overwrite
# The release only
rm -rf $DIR
cp -a _build/prod/rel/pinchflat $DIR
apt-get -y install python3-argcomplete python3-psutil python3-userpath apprise
