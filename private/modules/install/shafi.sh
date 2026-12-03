#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# Built in the cached clone (composer vendor in inc/vendor), then copied to $DIR without the docker files
CLONE dealfonso/shafi $VERSION $MODULE || exit 1
cd /home/ai/build/cache/clone/$MODULE
composer -n install --no-dev
rm -rf $DIR
mkdir -p $DIR
rsync -a --exclude .git --exclude Dockerfile --exclude bin --exclude install ./ $DIR/
# The rewrites written by install/install.php for a root url (AllowOverride FileInfo in the json)
cat > $DIR/.htaccess << 'EOF'
<IfModule mod_rewrite.c>
RewriteEngine On
RewriteBase /
RewriteRule ^index\.php$ - [L]
RewriteRule ^favicon\.ico$ - [L]
RewriteCond %{REQUEST_FILENAME} -f
RewriteRule ^(.*)$ - [L,QSA]
RewriteCond %{REQUEST_FILENAME} !-f
RewriteCond %{REQUEST_FILENAME} !-d
RewriteRule ^(.*)$ index.php?f=$1 [L,QSA]
</IfModule>
EOF
ln -sf /disk/admin/modules/shafi/config.php $DIR/config.php
