#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# As docker/single-process/Dockerfile, natively with the ruby 4.0 of the ruby module and the mysql2 adapter.
# .env, tmp/ and log/ are linked to /disk/admin/modules/huginn
# The client library of the mysql module (mysql 8.0), libmariadb-dev conflicts with it
apt-get -y install libmysqlclient-dev libxml2-dev libxslt1-dev libcurl4-openssl-dev libicu-dev graphviz shared-mime-info libyaml-dev
export PATH=/usr/local/ruby-4.0/bin:$PATH
export RAILS_ENV=production APP_SECRET_TOKEN=secret DATABASE_ADAPTER=mysql2 ON_HEROKU=true
FILE=huginn-${VERSION}.tar.gz
cd /home/ai/build
WGET https://github.com/huginn/huginn/archive/refs/tags/${VERSION}.tar.gz $FILE
rm -rf /home/ai/build/$MODULE
mkdir /home/ai/build/$MODULE
tar -xzf $FILE -C /home/ai/build/$MODULE --strip-components=1
cd /home/ai/build/$MODULE
gem install bundler -v "$(grep -A1 'BUNDLED WITH' Gemfile.lock | tail -n 1 | tr -d ' ')"
bundle config set --local path vendor/bundle
bundle config set --local without 'test development'
bundle install -j 4 || exit 1
npm install --production
bundle exec rake assets:clean assets:precompile || exit 1
rm -rf $DIR
mkdir -p $DIR
rsync -a --exclude /spec --exclude /tmp --exclude /log --exclude /.env --exclude /docker --exclude /deployment ./ $DIR/
ln -sf /disk/admin/modules/huginn/env $DIR/.env
ln -sf /disk/admin/modules/huginn/tmp $DIR/tmp
ln -sf /disk/admin/modules/huginn/log $DIR/log
