#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset aliasvault##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
PRIMARY="${CLOUDNAME}.maxi.cloud"
PASSWD=$(pwgen -s 16 1)
DBPASSP=$(pwgen -s 32 1)
D=/disk/admin/modules/aliasvault
A=/usr/local/modules/aliasvault
SERVICES="aliasvault.service aliasvaultadmin.service aliasvaultsmtp.service aliasvaulttaskrunner.service"

systemctl stop $SERVICES
# The password of postgres (md5 for local connections once the postgresql module is set up)
export PGPASSWORD=$(jq -r ".password // empty" /disk/admin/modules/_config_/postgresql.json 2> /dev/null)
su postgres -c "psql" << EOF
DROP DATABASE IF EXISTS aliasvaultdb;
DROP USER IF EXISTS aliasvaultuser;
CREATE USER aliasvaultuser WITH ENCRYPTED PASSWORD '${DBPASSP}';
CREATE DATABASE aliasvaultdb OWNER aliasvaultuser;
\q
EOF

# The secret files of the all-in-one init script (container mode of the services); the admin password hash by the install cli
rm -rf $D
mkdir -p $D/secrets
printf "%s" "$DBPASSP" > $D/secrets/postgres_password
openssl rand -base64 32 | tr -d "\n" > $D/secrets/jwt_key
openssl rand -base64 32 | tr -d "\n" > $D/secrets/data_protection_cert_pass
HASH=$(HOME=$D DOTNET_CLI_TELEMETRY_OPTOUT=1 $A/dotnet/dotnet $A/installcli/AliasVault.InstallCli.dll hash-password "$PASSWD" 2> /dev/null | tail -n 1)
printf "%s|%s" "$HASH" "$(date -u +%Y-%m-%dT%H:%M:%SZ)" > $D/secrets/admin_password_hash
chmod 700 $D/secrets
chmod 600 $D/secrets/*
# Alias mail domains: none until postfix relays a (sub)domain to the SMTP service on 127.0.0.1:8204
cat > $D/env << EOF
POSTGRES_HOST=127.0.0.1
POSTGRES_PORT=5432
POSTGRES_DATABASE=aliasvaultdb
POSTGRES_USER=aliasvaultuser
PRIVATE_EMAIL_DOMAINS=
HIDDEN_PRIVATE_EMAIL_DOMAINS=
PUBLIC_REGISTRATION_ENABLED=true
IP_LOGGING_ENABLED=false
SMTP_TLS_ENABLED=false
SMTP_ADVERTISED_HOSTNAME=aliasvault.${PRIMARY}
Logging__LogLevel__Default=Warning
EOF
cat > $D/appsettings.json << EOF
{
	"SupportEmail": "",
	"PublicRegistrationEnabled": "true",
	"DeploymentMode": "aio-build",
	"TermsUrl": ""
}
EOF
chmod 600 $D/env
chown -R admin:admin $D

# The API applies the database migrations at its start, the others wait for it
systemctl start aliasvault.service
for I in $(seq 90); do
	[ "$(curl -s -m 5 -o /dev/null -w "%{http_code}" http://127.0.0.1:8202/api/)" != "000" ] && break
	sleep 2
done
systemctl start aliasvaultadmin.service aliasvaultsmtp.service aliasvaulttaskrunner.service
systemctl enable $SERVICES

echo "{\"adminusername\":\"admin\", \"adminpassword\":\"${PASSWD}\", \"dbname\":\"aliasvaultdb\", \"dbuser\":\"aliasvaultuser\", \"dbpass\":\"${DBPASSP}\"}" > /disk/admin/modules/_config_/aliasvault.json
chown admin:admin /disk/admin/modules/_config_/aliasvault.json

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
