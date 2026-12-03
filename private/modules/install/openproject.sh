#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# As docker/prod of the project (slim image), natively with the ruby 3.4 of the ruby module: gems, angular assets, then the tree without node_modules
FILE=openproject-${VERSION}.tar.gz
cd /home/ai/build
WGET https://github.com/opf/openproject/archive/refs/tags/${VERSION}.tar.gz $FILE
rm -rf /home/ai/build/$MODULE
mkdir /home/ai/build/$MODULE
tar -xzf $FILE -C /home/ai/build/$MODULE --strip-components=1
apt-get -y install libpq-dev libffi-dev libyaml-dev unrtf tesseract-ocr poppler-utils catdoc imagemagick
cd /home/ai/build/$MODULE
export PATH=/usr/local/ruby-3.4/bin:/usr/local/bin:/usr/bin:/bin
# The Gemfile wants the ruby of .ruby-version (3.4.7): the installed 3.4
ruby -e 'print RUBY_VERSION' > .ruby-version
gem install bundler --no-document
bundle config set --local path vendor/bundle
bundle config set --local without 'test development'
bundle install -j 4 || exit 1
bundle config set --local deployment true
rm -rf vendor/bundle/ruby/*/cache
JOBS=4 npm install || exit 1
NODE_OPTIONS=--max-old-space-size=6144 SECRET_KEY_BASE=1 RAILS_ENV=production DATABASE_URL=nulldb://db \
	bin/rails openproject:plugins:register_frontend assets:precompile || exit 1
rm -rf /tmp/nulldb tmp/cache/assets node_modules frontend/node_modules frontend/.angular log/production.log
rm -rf $DIR
mkdir -p $DIR
rsync -a --exclude /tmp --exclude /log --exclude /spec --exclude /docker/dev --exclude /.git ./ $DIR/
cp config/database.production.yml $DIR/config/database.yml
# tmp/ (pids, file cache) and log/ are writable on /disk
ln -sfn /disk/admin/modules/openproject/tmp $DIR/tmp
ln -sfn /disk/admin/modules/openproject/log $DIR/log
