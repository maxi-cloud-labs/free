#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# As the Dockerfile of the project: mix release of the community edition (MIX_ENV=ce) with the elixir/erlang of the elixir module
FILE=plausible-${VERSION}.tar.gz
cd /home/ai/build
WGET https://github.com/plausible/analytics/archive/refs/tags/${VERSION}.tar.gz $FILE
rm -rf /home/ai/build/$MODULE
mkdir /home/ai/build/$MODULE
tar -xzf $FILE -C /home/ai/build/$MODULE --strip-components=1
# erlang-dev: the leex include of parsetools (floki), else installed only by a later module
apt-get -y install build-essential brotli erlang-dev
cd /home/ai/build/$MODULE
export MIX_ENV=ce NODE_ENV=production NODE_OPTIONS=--openssl-legacy-provider
mix local.hex --force || exit 1
mix local.rebar --force || exit 1
mix deps.get --only ce || exit 1
mix deps.compile || exit 1
npm install --prefix ./assets || exit 1
npm install --prefix ./tracker || exit 1
npm run deploy --prefix ./tracker || exit 1
mix assets.deploy || exit 1
mix phx.digest priv/static || exit 1
mix download_country_database || exit 1
mix release plausible || exit 1
rm -rf $DIR
cp -a _build/ce/rel/plausible $DIR
