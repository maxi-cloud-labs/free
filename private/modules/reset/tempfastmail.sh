#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset tempfastmail##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
PRIMARY="${CLOUDNAME}.maxi.cloud"
# The disposable addresses: <name>.<4 digits>@<cloud>.maxi.cloud (TemporaryEmailBoxGenerator), on the domain whose mail already
# reaches the board (MX, frp/HAProxy of scenario B); the other addresses of the domain stay mailboxes of dovecot
DOMAIN="${PRIMARY}"
EMAIL="admin@${PRIMARY}"
PASSWD=$(pwgen -s 16 1)
APIKEY=$(pwgen -s 32 1)
D=/disk/admin/modules/tempfastmail
L=/usr/local/modules/tempfastmail

systemctl stop tempfastmailcleanup.timer
rm -rf $D
mkdir -p $D/var $D/sqlite $D/uploads
cp -a $L/public/uploads.default/. $D/uploads/ 2> /dev/null
cat > $D/env.local << EOF
APP_ENV=prod
APP_DEBUG=0
APP_SECRET=$(openssl rand -hex 16)
DEFAULT_URI=https://tempfastmail.${PRIMARY}
CREATE_RECEIVED_EMAIL_API_AUTHORIZATION_KEY=${APIKEY}
DELETE_EMAILS_AND_INBOXES_OLDER_THAN_HOURS=48
EOF
chown -R www-data:www-data $D
chmod 640 $D/env.local

# No migrations in the project: the schema from the entities, the receiving domain, the admin of /admin (domains, blog)
cd $L
sudo -u www-data php bin/console doctrine:schema:update --force --no-interaction > $D/var/reset.log 2>&1 || echo "tempfastmail: schema failed, see $D/var/reset.log"
sudo -u www-data sqlite3 $D/sqlite/data.db "INSERT INTO domain (domain, active_until, premium) VALUES ('${DOMAIN}', '2099-12-31 00:00:00', 0);"
sudo -u www-data php bin/console app:make-user "$EMAIL" "$PASSWD" ROLE_ADMIN --no-interaction >> $D/var/reset.log 2>&1
sudo -u www-data php bin/console cache:warmup --no-interaction >> $D/var/reset.log 2>&1

# Mail of the disposable addresses to the app: accepted as virtual mailboxes (regexp map after the real ones), then piped by
# the transport tempfastmail (bin/receive-email, as www-data; an unknown box bounces)
RE="/^[^@]+\\.[0-9]{4}@$(echo "$DOMAIN" | sed 's/\./\\./g')\$/"
echo "$RE OK" > /etc/postfix/tempfastmail_recipients
echo "$RE tempfastmail:" > /etc/postfix/tempfastmail_transport
# Older setups: the relay domain tempfastmail.<cloud> and its transport line. -n: only an explicit value (the default is an
# unexpanded $compatibility_level expression)
RELAY=$(postconf -nh relay_domains | tr ',' ' ' | tr -s ' ' '\n' | grep -v "^tempfastmail\." | grep -v "^\$" | xargs)
if [ -n "$RELAY" ]; then
	postconf -e "relay_domains = $(echo $RELAY | sed 's/ /, /g')"
else
	postconf -X relay_domains
fi
touch /etc/postfix/transport
sed -i "/[[:space:]]tempfastmail:$/d" /etc/postfix/transport
postmap /etc/postfix/transport
postconf -e "transport_maps = hash:/etc/postfix/transport, regexp:/etc/postfix/tempfastmail_transport"
MAPS=$(postconf -h virtual_mailbox_maps | sed 's|,* *regexp:/etc/postfix/tempfastmail_recipients||')
postconf -e "virtual_mailbox_maps = ${MAPS}, regexp:/etc/postfix/tempfastmail_recipients"
if ! grep -q "^tempfastmail " /etc/postfix/master.cf; then
	cat >> /etc/postfix/master.cf << EOF
tempfastmail unix - n n - - pipe
  flags=Rq user=www-data argv=${L}/bin/receive-email \${sender} \${recipient}
EOF
fi
postconf -e "tempfastmail_destination_recipient_limit = 1"
systemctl reload postfix.service

systemctl enable --now tempfastmailcleanup.timer

echo "{\"email\":\"${EMAIL}\", \"password\":\"${PASSWD}\", \"domain\":\"${DOMAIN}\", \"apikey\":\"${APIKEY}\"}" > /disk/admin/modules/_config_/tempfastmail.json
chown admin:admin /disk/admin/modules/_config_/tempfastmail.json

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
