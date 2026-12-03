#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset stalwart##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
PRIMARY="${CLOUDNAME}.maxi.cloud"
D=/disk/admin/modules/stalwart
PORT=8158
TMPPASS=$(pwgen -s 24 1)
JMAP="curl -s -m 60 -u admin:${TMPPASS} -H Content-Type:application/json http://127.0.0.1:${PORT}/jmap/"
USING='"using":["urn:ietf:params:jmap:core","urn:stalwart:jmap"]'

# waitPort: wait until stalwart answers on its port
waitPort() {
	for I in $(seq 60); do
		curl -s -o /dev/null -m 2 http://127.0.0.1:${PORT}/ && return 0
		sleep 1
	done
	echo "stalwart doesn't answer on ${PORT}"
	return 1
}

systemctl stop stalwart.service
rm -rf $D
mkdir -p $D/data $D/logs
chown -R admin:admin $D

# 1) No config.json: bootstrap mode, only the setup API on PORT with a pinned temporary admin
cat > $D/env << EOF
STALWART_HOSTNAME=stalwart.${PRIMARY}
STALWART_PUBLIC_URL=https://stalwart.${PRIMARY}
STALWART_RECOVERY_MODE_PORT=${PORT}
STALWART_RECOVERY_ADMIN=admin:${TMPPASS}
EOF
chmod 600 $D/env
chown admin:admin $D/env
systemctl start stalwart.service
waitPort || exit 1

# The setup wizard (x:Bootstrap): sqlite data store, internal directory, log files, no ACME, manual DNS. It returns the permanent admin
ACCOUNT=$(curl -s -m 30 -u admin:${TMPPASS} http://127.0.0.1:${PORT}/jmap/session | jq -r '.primaryAccounts["urn:stalwart:jmap"] // .primaryAccounts["urn:ietf:params:jmap:core"] // "singleton"')
ID=$($JMAP -d "{${USING},\"methodCalls\":[[\"x:Bootstrap/get\",{\"accountId\":\"${ACCOUNT}\"},\"0\"]]}" | jq -r '.methodResponses[0][1].list[0].id')
R=$($JMAP -d "{${USING},\"methodCalls\":[[\"x:Bootstrap/set\",{\"accountId\":\"${ACCOUNT}\",\"update\":{\"${ID}\":{
	\"defaultHostname\":\"stalwart.${PRIMARY}\",
	\"defaultDomain\":\"${PRIMARY}\",
	\"requestTlsCertificate\":false,
	\"generateDkimKeys\":true,
	\"dataStore\":{\"@type\":\"Sqlite\",\"path\":\"$D/data\"},
	\"directory\":{\"@type\":\"Internal\"},
	\"dnsServer\":{\"@type\":\"Manual\"},
	\"tracer\":{\"@type\":\"Log\",\"path\":\"$D/logs\",\"prefix\":\"stalwart.log\",\"ansi\":false,\"enable\":true}
}}},\"0\"]]}")
USERNAME=$(echo "$R" | jq -r ".methodResponses[0][1].updated[\"${ID}\"].username // empty")
PASSWD=$(echo "$R" | jq -r ".methodResponses[0][1].updated[\"${ID}\"].secret // empty")
if [ -z "$USERNAME" ] || [ -z "$PASSWD" ] || [ ! -f $D/config.json ]; then
	echo "stalwart bootstrap failed: $R"
	exit 1
fi

# 2) Recovery mode (no default listeners are added): one plain http listener on localhost for Apache
systemctl stop stalwart.service
echo "STALWART_RECOVERY_MODE=true" >> $D/env
systemctl start stalwart.service
waitPort || exit 1
R=$($JMAP -d "{${USING},\"methodCalls\":[[\"x:NetworkListener/set\",{\"accountId\":\"${ACCOUNT}\",\"create\":{\"http\":{\"name\":\"http\",\"protocol\":\"http\",\"bind\":{\"127.0.0.1:${PORT}\":true},\"useTls\":false,\"implicitTls\":false}}},\"0\"]]}")
if [ "$(echo "$R" | jq -r '.methodResponses[0][1].created.http.id // empty')" = "" ]; then
	echo "stalwart listener failed: $R"
	exit 1
fi

# 3) Normal mode: as a listener exists, the defaults (25, 465, 993, 995, 4190, 443, 8080) aren't created
systemctl stop stalwart.service
sed -i -e '/^STALWART_RECOVERY/d' $D/env
chown -R admin:admin $D
systemctl start stalwart.service
systemctl enable stalwart.service

echo "{\"username\":\"${USERNAME}\", \"password\":\"${PASSWD}\"}" > /disk/admin/modules/_config_/stalwart.json
chown admin:admin /disk/admin/modules/_config_/stalwart.json

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
