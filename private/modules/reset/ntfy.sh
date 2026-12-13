#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset ntfy##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
PASSWD=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/" 12 1)
D=/disk/admin/modules/ntfy

systemctl stop ntfy.service
rm -rf $D
mkdir -p $D/attachments
# Nothing without an account (phones and scripts log in), the web app gets the token of the admin from Apache2
cat > $D/server.yml << EOF
base-url: "https://ntfy.${CLOUDNAME}.maxi.cloud"
listen-http: "127.0.0.1:8229"
behind-proxy: true
cache-file: "${D}/cache.db"
auth-file: "${D}/user.db"
auth-default-access: "deny-all"
attachment-cache-dir: "${D}/attachments"
enable-login: true
EOF
chown -R admin:admin $D
# The users are added once the server created its auth file
systemctl start ntfy.service
systemctl enable ntfy.service
for I in $(seq 30); do
	[ -s $D/user.db ] && break
	sleep 1
done
su admin -c "NTFY_PASSWORD='${PASSWD}' /usr/local/bin/ntfy user --config $D/server.yml add --role=admin '${CLOUDNAME}'" > /dev/null
TOKEN=$(su admin -c "/usr/local/bin/ntfy token --config $D/server.yml add '${CLOUDNAME}'" 2>&1 | grep -o "tk_[A-Za-z0-9]*")
[ -n "$TOKEN" ] || echo "ntfy: token creation failed"
# AppRemoteUser (mod_app) sets Remote-User for the admin only: its requests without credentials get the token,
# as does the sign-in of the web app (POST /v1/account/token with the Basic of the form): the Automatic Login button
# logs the admin in whatever the form holds
echo "RequestHeader set Authorization \"Bearer ${TOKEN}\" \"expr=-n req('Remote-User') && (-z req('Authorization') || (%{REQUEST_METHOD} == 'POST' && %{REQUEST_URI} == '/v1/account/token'))\"" > $D/apache2.conf
chown root:root $D/apache2.conf
chmod 600 $D/apache2.conf
echo "{\"username\":\"${CLOUDNAME}\", \"password\":\"${PASSWD}\", \"token\":\"${TOKEN}\"}" > /disk/admin/modules/_config_/ntfy.json
chown admin:admin /disk/admin/modules/_config_/ntfy.json

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
