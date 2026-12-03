#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# As the Dockerfile of the project, natively: gems (ruby 4.0 of the ruby module), shakapacker packs, fonts, pdfium (glibc build) and the fields model.
# Runtime data (sqlite, attachments, docuseal.env) is in WORKDIR=/disk/admin/modules/docuseal, tmp/ and log/ are linked there
apt-get -y install libvips42t64 libvips-dev libsqlite3-dev libpq-dev libyaml-dev redis-server fontconfig
export PATH=/usr/local/ruby-4.0/bin:$PATH
FILE=docuseal-${VERSION}.tar.gz
cd /home/ai/build
WGET https://github.com/docusealco/docuseal/archive/refs/tags/${VERSION}.tar.gz $FILE
WGET https://github.com/satbyy/go-noto-universal/releases/download/v7.0/GoNotoKurrent-Regular.ttf
WGET https://github.com/satbyy/go-noto-universal/releases/download/v7.0/GoNotoKurrent-Bold.ttf
WGET https://github.com/impallari/DancingScript/raw/master/fonts/DancingScript-Regular.otf
WGET https://github.com/docusealco/fields-detection/releases/download/2.0.0/model_704_int8.onnx
WGET https://github.com/bblanchon/pdfium-binaries/releases/download/chromium%2F8193/pdfium-linux-arm64.tgz pdfium-linux-arm64-8193.tgz
rm -rf /home/ai/build/$MODULE
mkdir /home/ai/build/$MODULE
tar -xzf $FILE -C /home/ai/build/$MODULE --strip-components=1
cd /home/ai/build/$MODULE
# Gemfile pins ruby 4.0.5: any 4.0 patch release
sed -i "s/^ruby '4.0.5'/ruby '~> 4.0.5'/" Gemfile
# Paths of the container: /fonts, /app/tmp/model.onnx, and puma listening on all interfaces
grep -rl "/fonts/" app lib config | xargs sed -i "s@'/fonts/@'$DIR/fonts/@g"
sed -i "s@Rails.root.join('tmp/model.onnx')@Rails.root.join('vendor/model.onnx')@" lib/templates/image_to_fields.rb
sed -i "s@^port ENV.fetch('PORT', 3000)@bind \"tcp://127.0.0.1:#{ENV.fetch('PORT', 3000)}\"@" config/puma.rb
gem install bundler -v "$(grep -A1 'BUNDLED WITH' Gemfile.lock | tail -n 1 | tr -d ' ')"
bundle config set --local deployment true
bundle config set --local without 'development test'
bundle install -j 4 || exit 1
yarn install --network-timeout 1000000
RAILS_ENV=production NODE_ENV=production ./bin/shakapacker || exit 1
rm -rf $DIR
mkdir -p $DIR/fonts $DIR/vendor/lib
rsync -a --exclude node_modules --exclude /spec --exclude /tmp --exclude /log --exclude app/javascript ./ $DIR/
cd /home/ai/build
cp GoNotoKurrent-Regular.ttf GoNotoKurrent-Bold.ttf DancingScript-Regular.otf $DIR/fonts/
mkdir -p $DIR/public/fonts
ln -sf $DIR/fonts/DancingScript-Regular.otf $DIR/public/fonts/
cp model_704_int8.onnx $DIR/vendor/model.onnx
tar -xzf pdfium-linux-arm64-8193.tgz -C $DIR/vendor lib/libpdfium.so
cp $DIR/.version $DIR/public/version
ln -sf /disk/admin/modules/docuseal/tmp $DIR/tmp
ln -sf /disk/admin/modules/docuseal/log $DIR/log
rm -f GoNotoKurrent-Regular.ttf GoNotoKurrent-Bold.ttf DancingScript-Regular.otf model_704_int8.onnx pdfium-linux-arm64-8193.tgz $FILE
# db/schema.rb is a postgresql dump (::text casts): without it, sqlite runs the portable migrations
rm -f $DIR/db/schema.rb
