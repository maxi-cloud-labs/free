#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset passbolt##################"
DATE=$(date +%s)
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
EMAIL="admin@${CLOUDNAME}.maxi.cloud"
DBPASSM=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/" 12 1)
SALT=$(tr -dc 'a-f0-9' < /dev/urandom | head -c 64)

mysql --defaults-file=/disk/admin/modules/mysql/conf.txt << EOF
DROP DATABASE IF EXISTS passboltDB;
CREATE DATABASE passboltDB CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
DROP USER IF EXISTS 'passboltUser'@'localhost';
CREATE USER 'passboltUser'@'localhost' IDENTIFIED BY '${DBPASSM}';
GRANT ALL PRIVILEGES ON passboltDB.* TO 'passboltUser'@'localhost';
FLUSH PRIVILEGES;
EOF

rm -rf /disk/admin/modules/passbolt
mkdir -p /disk/admin/modules/passbolt/gpg /disk/admin/modules/passbolt/gnupg /disk/admin/modules/passbolt/tmp /disk/admin/modules/passbolt/logs /disk/admin/modules/passbolt/jwt
chmod 700 /disk/admin/modules/passbolt/gnupg

# The server key (no passphrase, as required by Passbolt), in the keyring of the web server
G="gpg --homedir /disk/admin/modules/passbolt/gnupg --batch"
$G --quick-gen-key --passphrase "" "Passbolt of ${CLOUDNAME} <${EMAIL}>" rsa3072 default never > /dev/null 2>&1
FINGERPRINT=$($G --list-keys --with-colons | awk -F: '/^fpr/{print $10; exit}')
$G --armor --export "${FINGERPRINT}" > /disk/admin/modules/passbolt/gpg/serverkey.asc
$G --armor --export-secret-keys "${FINGERPRINT}" > /disk/admin/modules/passbolt/gpg/serverkey_private.asc

cat > /disk/admin/modules/passbolt/passbolt.php << EOF
<?php
return [
	'App' => [
		'fullBaseUrl' => 'https://passbolt.${CLOUDNAME}.maxi.cloud',
	],
	'Security' => [
		'salt' => '${SALT}',
	],
	'Datasources' => [
		'default' => [
			'host' => 'localhost',
			'username' => 'passboltUser',
			'password' => '${DBPASSM}',
			'database' => 'passboltDB',
		],
	],
	'EmailTransport' => [
		'default' => [
			'host' => 'localhost',
			'port' => 25,
			'username' => null,
			'password' => null,
			'tls' => null,
		],
	],
	'Email' => [
		'default' => [
			'from' => ['${EMAIL}' => 'Passbolt'],
		],
	],
	'passbolt' => [
		'gpg' => [
			'keyring' => '/disk/admin/modules/passbolt/gnupg',
			'serverKey' => [
				'fingerprint' => '${FINGERPRINT}',
				'public' => CONFIG . 'gpg' . DS . 'serverkey.asc',
				'private' => CONFIG . 'gpg' . DS . 'serverkey_private.asc',
			],
		],
		'ssl' => [
			'force' => false,
		],
	],
];
EOF
chmod 640 /disk/admin/modules/passbolt/passbolt.php
chown -R www-data:admin /disk/admin/modules/passbolt
# The JWT key pair (what bin/cake passbolt create_jwt_keys does): the install wants the directory not writable by www-data
J=/disk/admin/modules/passbolt/jwt
openssl genrsa -out $J/jwt.key 4096 2> /dev/null
openssl rsa -in $J/jwt.key -outform PEM -pubout -out $J/jwt.pem 2> /dev/null
chown -R root:www-data $J
chmod 750 $J
chmod 640 $J/jwt.key $J/jwt.pem

cd /usr/local/modules/passbolt
# GNUPGHOME: the install checks it before reading the keyring of the config (the home of www-data otherwise)
sudo -u www-data env GNUPGHOME=/disk/admin/modules/passbolt/gnupg bin/cake passbolt install --no-admin --force > /tmp/reset-passbolt-${DATE}.log 2>&1
# The admin finishes the registration with the link (browser extension needed), also kept in the config of the module
LINK=$(sudo -u www-data env GNUPGHOME=/disk/admin/modules/passbolt/gnupg bin/cake passbolt register_user -u "${EMAIL}" -f "${CLOUDNAME}" -l Admin -r admin 2>&1 | grep -o 'https://[^ ]*setup[^ ]*' | head -n 1)
echo "{\"email\":\"${EMAIL}\", \"setup\":\"${LINK}\", \"dbname\":\"passboltDB\", \"dbuser\":\"passboltUser\", \"dbpass\":\"${DBPASSM}\"}" > /disk/admin/modules/_config_/passbolt.json
chown admin:admin /disk/admin/modules/_config_/passbolt.json

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
