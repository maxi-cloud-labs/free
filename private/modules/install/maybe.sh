#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# As the Dockerfile of the project, natively with the ruby 3.4 of the ruby module. storage/, tmp/ and log/ are linked to /disk/admin/modules/maybe
apt-get -y install libvips42t64 libpq-dev postgresql-client libyaml-dev
export PATH=/usr/local/ruby-3.4/bin:$PATH
export RAILS_ENV=production
FILE=maybe-${VERSION}.tar.gz
cd /home/ai/build
WGET https://github.com/maybe-finance/maybe/archive/refs/tags/${VERSION}.tar.gz $FILE
rm -rf /home/ai/build/$MODULE
mkdir /home/ai/build/$MODULE
tar -xzf $FILE -C /home/ai/build/$MODULE --strip-components=1
cd /home/ai/build/$MODULE
# Gemfile takes the exact ruby of .ruby-version (3.4.1): the installed 3.4
ruby -e 'print RUBY_VERSION' > .ruby-version
gem install bundler -v "$(grep -A1 'BUNDLED WITH' Gemfile.lock | tail -n 1 | tr -d ' ')"
bundle config set --local deployment true
bundle config set --local without development
bundle install -j 4 || exit 1
SECRET_KEY_BASE_DUMMY=1 ./bin/rails assets:precompile || exit 1
rm -rf $DIR
mkdir -p $DIR
rsync -a --exclude /test --exclude /tmp --exclude /log --exclude /storage ./ $DIR/
ln -sf /disk/admin/modules/maybe/tmp $DIR/tmp
ln -sf /disk/admin/modules/maybe/log $DIR/log
ln -sf /disk/admin/modules/maybe/storage $DIR/storage
