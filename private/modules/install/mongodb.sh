#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

curl -fsSL https://www.mongodb.org/static/pgp/server-8.0.asc | sudo gpg --dearmor -o /etc/apt/keyrings/mongodb.gpg
echo "deb [arch=arm64 signed-by=/etc/apt/keyrings/mongodb.gpg] https://repo.mongodb.org/apt/ubuntu noble/mongodb-org/8.2 multiverse" > /etc/apt/sources.list.d/mongodb.list
apt-get update
apt-get -y install mongodb-org
sed -i -e "s|^  dbPath:.*|  dbPath: /disk/admin/modules/mongodb|" /etc/mongod.conf
# Once (a second key is a YAML error that stops mongod), as a block the replica set of appsmith can extend (keyFile)
sed -i "/^security.authorization: enabled$/d" /etc/mongod.conf
grep -q "^security:" /etc/mongod.conf || printf "security:\n  authorization: enabled\n" >> /etc/mongod.conf
rm -f /usr/lib/systemd/system/mongod.service
