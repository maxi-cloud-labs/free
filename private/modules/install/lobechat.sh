#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cd /home/ai/build/cache/clone/lobechat
# pnpm refuses to install (and to run scripts) while dependency build scripts aren't approved
grep -q "^dangerouslyAllowAllBuilds:" pnpm-workspace.yaml || echo "dangerouslyAllowAllBuilds: true" >> pnpm-workspace.yaml
pnpm install

KEY_VAULTS_SECRET=$(tr -dc 'a-f0-9' < /dev/urandom | head -c 32)
BETTER_AUTH_SECRET=$(tr -dc 'a-f0-9' < /dev/urandom | head -c 32)
QSTASH_TOKEN=$(tr -dc 'a-f0-9' < /dev/urandom | head -c 32)
dbpass=$(pwgen -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/" 12 1)

sudo -u postgres psql << EOF
DROP DATABASE IF EXISTS lobechatdb;
CREATE DATABASE lobechatdb;
DROP USER IF EXISTS lobechatuser;
CREATE USER lobechatuser WITH ENCRYPTED PASSWORD '${dbpass}';
GRANT ALL PRIVILEGES ON DATABASE lobechatdb TO lobechatuser;
\c lobechatdb
GRANT ALL ON SCHEMA public TO lobechatuser;
CREATE EXTENSION vector;
\dx
\q
EOF

cat > .env << EOF
REDIS_URL=redis://localhost:6379
REDIS_PREFIX=lobechat
DATABASE_URL=postgres://lobechatuser:${dbpass}@127.0.0.1:5432/lobechatdb?sslmode=disable
KEY_VAULTS_SECRET=${KEY_VAULTS_SECRET}
BETTER_AUTH_SECRET=${BETTER_AUTH_SECRET}
QSTASH_TOKEN=${QSTASH_TOKEN}
EOF

export APP_URL=http://localhost:3210
sed -i -e "s/NODE_OPTIONS=--max-old-space-size=6144/NODE_OPTIONS=--max-old-space-size=4096/" package.json
sync
echo 3 > /proc/sys/vm/drop_caches
pnpm run build
sync
echo 3 > /proc/sys/vm/drop_caches

rm -rf $DIR
mkdir -p $DIR
rsync -a --exclude .git --exclude tests --exclude e2e ./ $DIR/
cd $DIR
rm -f .env
ln -sf /disk/admin/modules/lobechat/env .env
# The terms of LobeHub (cloud) asked before the sign-in on every new browser: taken as accepted (the stored answer of
# AuthAgreement is read as true), the 2-step sign-in form then goes straight from the email to the password
perl -0pi -e 's/(agreement-accepted:v1`,\w+=\(\)=>\{try\{return )localStorage\.getItem\(\w+\)===`true`/${1}!0/' dist/auth/assets/index.auth-*.js public/_spa-auth/assets/index.auth-*.js
grep -q 'agreement-accepted:v1`,[A-Za-z]*=()=>{try{return !0' public/_spa-auth/assets/index.auth-*.js || echo "lobechat: agreement patch failed"
