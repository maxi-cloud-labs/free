#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# As discourse_docker without docker: gems with the ruby of trixie, assets precompiled (ember build with pnpm 9).
# Unicorn (127.0.0.1) runs sidekiq too (UNICORN_SIDEKIQS). tmp/, log/, public/uploads, public/backups are linked to /disk/admin/modules/discourse
apt-get -y install ruby ruby-dev libpq-dev libxml2-dev libxslt1-dev libyaml-dev libjpeg-turbo-progs optipng pngquant jhead gifsicle imagemagick brotli libvips42t64 postgresql-client
export RAILS_ENV=production
FILE=discourse-${VERSION}.tar.gz
cd /home/ai/build
WGET https://github.com/discourse/discourse/archive/refs/tags/${VERSION}.tar.gz $FILE
rm -rf /home/ai/build/$MODULE
mkdir /home/ai/build/$MODULE
tar -xzf $FILE -C /home/ai/build/$MODULE --strip-components=1
cd /home/ai/build/$MODULE
gem install bundler -v "$(grep -A1 'BUNDLED WITH' Gemfile.lock | tail -n 1 | tr -d ' ')"
bundle config set --local deployment true
bundle config set --local without 'development test'
# The libv8-node gem ships vendor/v8/aarch64-linux, mini_racer links vendor/v8/aarch64-linux-gnu (platform of the debian ruby)
if ! bundle install -j 4; then
	for V in vendor/bundle/ruby/3.3.0/gems/libv8-node-*/vendor/v8; do
		[ -d $V/aarch64-linux ] && ln -sfn aarch64-linux $V/aarch64-linux-gnu
	done
	bundle install -j 4 || exit 1
fi
# package.json wants pnpm 9
npx -y pnpm@9 install --frozen-lockfile || exit 1
mkdir -p /home/ai/build/bin
printf '#!/bin/sh\nexec npx -y pnpm@9 "$@"\n' > /home/ai/build/bin/pnpm
chmod +x /home/ai/build/bin/pnpm
# assets:precompile loads the app (database settings not used for the build)
PATH=/home/ai/build/bin:$PATH SKIP_DB_AND_REDIS=1 LOAD_PLUGINS=0 NODE_OPTIONS=--max-old-space-size=4096 bundle exec rake assets:precompile || exit 1
rm -rf $DIR
mkdir -p $DIR
rsync -a --exclude /spec --exclude /tmp --exclude /log --exclude public/uploads --exclude public/backups --exclude node_modules --exclude app/assets/javascripts/node_modules ./ $DIR/
# The node_modules files read at runtime: PrettyText (markdown cooking in mini_racer) and the theme settings migrations,
# the ember version of the theme compiler (lib/ember_cli.rb), the highlight.js languages (lib/highlight_js.rb)
for F in discourse/node_modules/loader.js/dist/loader/loader.js discourse-markdown-it/node_modules/markdown-it/dist/markdown-it.js \
	discourse-markdown-it/node_modules/xss/dist/xss.js discourse/node_modules/ember-source/package.json \
	discourse/node_modules/@highlightjs/cdn-assets; do
	mkdir -p "$(dirname "$DIR/app/assets/javascripts/$F")"
	cp -rL "app/assets/javascripts/$F" "$DIR/app/assets/javascripts/$F" || exit 1
done
# Symlinks made by the build into the build tree (public/fonts → the discourse-fonts gem) are retargeted into $DIR
find $DIR -type l -lname '/home/ai/build/discourse/*' | while read -r L; do
	ln -sfn "$DIR/$(readlink "$L" | sed 's|^/home/ai/build/discourse/||')" "$L"
done
# db:migrate (and a theme compile without it) builds tmp/theme-transpiler.js with "pnpm -C=app/assets/javascripts/theme-transpiler
# node build.js", which needs node_modules: the one of the build is kept, printed by the pnpm of pnpm-shim (PATH of the service
# and of the reset)
cp tmp/theme-transpiler.js $DIR/theme-transpiler.js || exit 1
mkdir -p $DIR/pnpm-shim
printf '#!/bin/sh\nexec cat /usr/local/modules/discourse/theme-transpiler.js\n' > $DIR/pnpm-shim/pnpm
chmod +x $DIR/pnpm-shim/pnpm
ln -sf /disk/admin/modules/discourse/tmp $DIR/tmp
ln -sf /disk/admin/modules/discourse/log $DIR/log
ln -sf /disk/admin/modules/discourse/uploads $DIR/public/uploads
ln -sf /disk/admin/modules/discourse/backups $DIR/public/backups
# Discourse links the public/ of each plugin into public/plugins at boot
rm -rf $DIR/public/plugins
ln -sfn /disk/admin/modules/discourse/plugins $DIR/public/plugins
# ... and writes the extra js of each plugin into app/assets/javascripts/plugins
ln -sfn /disk/admin/modules/discourse/jsplugins $DIR/app/assets/javascripts/plugins
