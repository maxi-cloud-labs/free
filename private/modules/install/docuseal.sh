#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# As the Dockerfile of the project, natively: gems (ruby 4.0 of the ruby module), shakapacker packs, fonts, pdfium (patched build of docusealco) and the fields model.
# Runtime data (sqlite, attachments, docuseal.env) is in WORKDIR=/disk/admin/modules/docuseal, tmp/ and log/ are linked there
apt-get -y install libvips42t64 libvips-dev libsqlite3-dev libpq-dev libyaml-dev redis-server fontconfig patchelf unzip binutils
export PATH=/usr/local/ruby-4.0/bin:$PATH
FILE=docuseal-${VERSION}.tar.gz
cd /home/ai/build
WGET https://github.com/docusealco/docuseal/archive/refs/tags/${VERSION}.tar.gz $FILE
WGET https://github.com/satbyy/go-noto-universal/releases/download/v7.0/GoNotoKurrent-Regular.ttf
WGET https://github.com/satbyy/go-noto-universal/releases/download/v7.0/GoNotoKurrent-Bold.ttf
WGET https://github.com/impallari/DancingScript/raw/master/fonts/DancingScript-Regular.otf
WGET https://github.com/docusealco/fields-detection/releases/download/2.0.0/model_704_int8.onnx
rm -rf /home/ai/build/$MODULE
mkdir /home/ai/build/$MODULE
tar -xzf $FILE -C /home/ai/build/$MODULE --strip-components=1
# PDFium: since 3.1.0 lib/pdfium.rb needs functions of the patched build of docusealco (FPDF_HasOnlyDSSChanges, ...), published only
# for musl (Alpine image), not in the glibc builds of bblanchon. The release and checksum of the Dockerfile of this version, its libc
# dependency (musl's libc.so) changed to glibc's libc.so.6 by patchelf
PDFIUMREL=$(grep -o "pdfium-binaries/releases/download/[0-9]*" /home/ai/build/$MODULE/Dockerfile | head -1 | cut -d/ -f4)
PDFIUMSUM=$(grep "aarch64)" /home/ai/build/$MODULE/Dockerfile | grep -o "[0-9a-f]\{64\}")
[ -n "$PDFIUMREL" ] && [ -n "$PDFIUMSUM" ] || { echo "docuseal: no pdfium release in the Dockerfile"; exit 1; }
WGET https://github.com/docusealco/pdfium-binaries/releases/download/${PDFIUMREL}/pdfium-musl-aarch64.zip pdfium-musl-aarch64-${PDFIUMREL}.zip
echo "${PDFIUMSUM}  pdfium-musl-aarch64-${PDFIUMREL}.zip" | sha256sum -c - || exit 1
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
unzip -o -q pdfium-musl-aarch64-${PDFIUMREL}.zip lib/libpdfium.so -d $DIR/vendor
patchelf --replace-needed libc.so libc.so.6 $DIR/vendor/lib/libpdfium.so || exit 1
# atexit is a function of musl's libc.so, glibc exports only __cxa_atexit (its atexit is in the static libc_nonshared.a):
# a one-function library next to libpdfium.so ("undefined symbol: atexit" at dlopen otherwise)
cat > /home/ai/build/$MODULE/atexit.c << EOF
extern int __cxa_atexit(void (*f)(void *), void *arg, void *dso);
extern void *__dso_handle;
int atexit(void (*f)(void)) {
	return __cxa_atexit((void (*)(void *))f, 0, __dso_handle);
}
EOF
gcc -O2 -shared -fPIC -o $DIR/vendor/lib/libpdfium-atexit.so /home/ai/build/$MODULE/atexit.c || exit 1
# musl's libc.so also has the math functions (sinf...), glibc has them in libm.so.6
patchelf --add-needed libm.so.6 --add-needed libpdfium-atexit.so --set-rpath '$ORIGIN' $DIR/vendor/lib/libpdfium.so || exit 1
# Every other global symbol it imports must be in glibc's libc.so.6 or libm.so.6 (the weak ones may stay unresolved)
for S in $(readelf -W --dyn-syms $DIR/vendor/lib/libpdfium.so | awk '$5=="GLOBAL" && $7=="UND" { sub(/@.*/,"",$8); print $8 }'); do
	[ "$S" = "atexit" ] && continue
	readelf -W --dyn-syms /lib/aarch64-linux-gnu/libc.so.6 /lib/aarch64-linux-gnu/libm.so.6 | awk '$7!="UND" { sub(/@.*/,"",$8); print $8 }' | grep -qx "$S" || { echo "docuseal: $S of libpdfium.so not in glibc"; exit 1; }
done
# Every function bound by lib/pdfium.rb, or puma fails at its start (FFI::NotFoundError)
for F in $(grep -o "attach_function :[A-Za-z0-9_]*" $DIR/lib/pdfium.rb | cut -d: -f2); do
	readelf -W --dyn-syms $DIR/vendor/lib/libpdfium.so | grep -qw "$F" || { echo "docuseal: $F not in libpdfium.so"; exit 1; }
done
cp $DIR/.version $DIR/public/version
ln -sf /disk/admin/modules/docuseal/tmp $DIR/tmp
ln -sf /disk/admin/modules/docuseal/log $DIR/log
rm -f GoNotoKurrent-Regular.ttf GoNotoKurrent-Bold.ttf DancingScript-Regular.otf model_704_int8.onnx pdfium-musl-aarch64-${PDFIUMREL}.zip $FILE
# db/schema.rb is a postgresql dump (::text casts): without it, sqlite runs the portable migrations
rm -f $DIR/db/schema.rb
