#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset wordpress##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
PRIMARY="${CLOUDNAME}.maxi.cloud"
URL="https://wordpress.${PRIMARY}"
EMAIL="admin@${PRIMARY}"
PASSWD=$(pwgen -s 14 1)
DBPASS=$(pwgen -s 16 1)
D=/disk/admin/modules/wordpress
CONF=/etc/wordpress/config-default.php

mysql --defaults-file=/disk/admin/modules/mysql/conf.txt << EOF
DROP DATABASE IF EXISTS wordpressDB;
CREATE DATABASE wordpressDB CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
DROP USER IF EXISTS 'wordpressUser'@'localhost';
CREATE USER 'wordpressUser'@'localhost' IDENTIFIED BY '${DBPASS}';
GRANT ALL PRIVILEGES ON wordpressDB.* TO 'wordpressUser'@'localhost';
FLUSH PRIVILEGES;
EOF

# wp-content of the package (themes linked to /usr/share/wordpress, plugins, languages) copied to /disk, writable by Apache2
# (uploads, plugins and themes installed from the admin pages). Served as /wp-content-maxi (link of install/wordpress.sh)
rm -rf $D
mkdir -p $D
cp -a /var/lib/wordpress/wp-content $D/wp-content
mkdir -p $D/wp-content/uploads $D/wp-content/upgrade
chown -R www-data:www-data $D/wp-content
ln -sfn $D/wp-content /usr/share/wordpress/wp-content-maxi

# The config of every host name (wp-config.php of Debian reads config-<host>.php, then config-default.php)
salt() {
	pwgen -s 64 1
}
cat > $CONF << EOF
<?php
define("DB_NAME", "wordpressDB");
define("DB_USER", "wordpressUser");
define("DB_PASSWORD", "${DBPASS}");
define("DB_HOST", "localhost");
define("DB_CHARSET", "utf8mb4");
define("AUTH_KEY", "$(salt)");
define("SECURE_AUTH_KEY", "$(salt)");
define("LOGGED_IN_KEY", "$(salt)");
define("NONCE_KEY", "$(salt)");
define("AUTH_SALT", "$(salt)");
define("SECURE_AUTH_SALT", "$(salt)");
define("LOGGED_IN_SALT", "$(salt)");
define("NONCE_SALT", "$(salt)");
define("WP_HOME", "${URL}");
define("WP_SITEURL", "${URL}");
define("WP_CONTENT_DIR", "${D}/wp-content");
define("WP_CONTENT_URL", "${URL}/wp-content-maxi");
// Plugins and themes installed without FTP (wp-content is www-data's)
define("FS_METHOD", "direct");
EOF
chown root:www-data $CONF
chmod 640 $CONF

# Installation (wp-admin/install.php) on the command line: tables, site title, admin account
cat > $D/install.php << 'PHPEOF'
<?php
$_SERVER["HTTP_HOST"] = getenv("WP_HOST");
$_SERVER["HTTPS"] = "on";
$_SERVER["REQUEST_URI"] = "/";
define("WP_INSTALLING", true);
require "/usr/share/wordpress/wp-load.php";
require_once ABSPATH . "wp-admin/includes/upgrade.php";
$result = wp_install(getenv("WP_TITLE"), "admin", getenv("WP_EMAIL"), false, "", wp_slash(getenv("WP_PASSWD")), "en_US");
echo is_wp_error($result) ? "Error: " . $result->get_error_message() . "\n" : "Installed, user " . $result["user_id"] . "\n";
PHPEOF
WP_HOST="wordpress.${PRIMARY}" WP_TITLE="${CLOUDNAME}" WP_EMAIL="${EMAIL}" WP_PASSWD="${PASSWD}" su www-data -s /bin/sh -c "php $D/install.php" > $D/install.log 2>&1
grep -q "^Installed" $D/install.log || echo "wordpress: install failed, see $D/install.log"
rm -f $D/install.php
chmod 600 $D/install.log

echo "{\"username\":\"admin\", \"password\":\"${PASSWD}\", \"email\":\"${EMAIL}\", \"dbname\":\"wordpressDB\", \"dbuser\":\"wordpressUser\", \"dbpass\":\"${DBPASS}\"}" > /disk/admin/modules/_config_/wordpress.json
chown admin:admin /disk/admin/modules/_config_/wordpress.json

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
