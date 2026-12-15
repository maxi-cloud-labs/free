#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset fider##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
PRIMARY="${CLOUDNAME}.maxi.cloud"
EMAIL="admin@${PRIMARY}"
DBPASSP=$(pwgen -s 16 1)
D=/disk/admin/modules/fider
PORT=8185

systemctl stop fider.service
# The password of postgres (md5 for local connections once the postgresql module is set up)
export PGPASSWORD=$(jq -r ".password // empty" /disk/admin/modules/_config_/postgresql.json 2> /dev/null)
su postgres -c "psql" << EOF
DROP DATABASE IF EXISTS fiderdb;
DROP USER IF EXISTS fideruser;
CREATE USER fideruser WITH ENCRYPTED PASSWORD '${DBPASSP}';
CREATE DATABASE fiderdb OWNER fideruser;
\q
EOF

rm -rf $D
mkdir -p $D
# Single host mode, mails (sign-in links: fider has no passwords) through the local postfix
cat > $D/env << EOF
HOST=127.0.0.1
PORT=${PORT}
BASE_URL=https://fider.${PRIMARY}
DATABASE_URL=postgres://fideruser:${DBPASSP}@127.0.0.1:5432/fiderdb?sslmode=disable
JWT_SECRET=$(pwgen -s 64 1)
EMAIL_NOREPLY=fider@${PRIMARY}
EMAIL_SMTP_HOST=localhost
EMAIL_SMTP_PORT=25
EMAIL_SMTP_ENABLE_STARTTLS=false
EOF
chmod 600 $D/env
chown -R admin:admin $D
systemctl start fider.service
systemctl enable fider.service

# The installation page (POST /_api/tenants) sends a verification link: the reset follows it itself, which creates the admin
for I in $(seq 60); do
	curl -s -o /dev/null http://127.0.0.1:${PORT}/_health && break
	sleep 1
done
curl -s -H "Content-Type: application/json" http://127.0.0.1:${PORT}/_api/tenants -d "{\"tenantName\":\"${CLOUDNAME}\",\"name\":\"Admin\",\"email\":\"${EMAIL}\",\"legalAgreement\":true}"
echo
KEY=$(su postgres -c "psql -t -A -d fiderdb -c \"SELECT key FROM email_verifications ORDER BY id DESC LIMIT 1\"")
curl -s -o /dev/null -w "verify %{http_code}\n" "http://127.0.0.1:${PORT}/signup/verify?k=${KEY}"

echo "{\"email\":\"${EMAIL}\", \"dbname\":\"fiderdb\", \"dbuser\":\"fideruser\", \"dbpass\":\"${DBPASSP}\"}" > /disk/admin/modules/_config_/fider.json
chown admin:admin /disk/admin/modules/_config_/fider.json

# Automatic login of the admin: Fider has no password, its sign-in is a code sent by email. /_fdlogin.php (the homepage)
# stores a sign-in code as Fider does (email_verifications, kind 1, 15 min, no email sent) when mod_app has set Remote-User
# (AppRemoteUser header: the admin only), verifies it and gives the session cookie to the browser. The database password is
# in the Apache config
cat > $D/fdlogin.php << 'PHPEOF'
<?php
header("Cache-Control: no-store");
$dbpass = $_SERVER["FDLOGIN_DBPASS"] ?? "";
$email = $_SERVER["FDLOGIN_EMAIL"] ?? "";
if (empty($_SERVER["HTTP_REMOTE_USER"]) || $dbpass === "" || $email === "") {
	header("Location: /");
	exit;
}
// This page isn't proxied: a hibernated Fider gets no 503 wake from Apache. The starting page of the wake chain (as its
// ErrorDocument) wakes it and reloads this page every 3 s until it is ready
$ch = curl_init("http://127.0.0.1:8185/_health");
curl_setopt_array($ch, [CURLOPT_RETURNTRANSFER => true, CURLOPT_TIMEOUT => 3]);
curl_exec($ch);
if (curl_getinfo($ch, CURLINFO_RESPONSE_CODE) != 200) {
	$_GET["m"] = "fider";
	$_SERVER["REDIRECT_STATUS"] = "503";
	include "/usr/local/modules/apache2/pages/starting.php";
	exit;
}
$code = sprintf("%06d", random_int(0, 999999));
try {
	$db = new PDO("pgsql:host=127.0.0.1;dbname=fiderdb", "fideruser", $dbpass, [PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION]);
	$q = $db->prepare("INSERT INTO email_verifications (tenant_id, email, name, created_at, key, kind, user_id, expires_at) SELECT tenant_id, email, '', now(), ?, 1, id, now() + interval '15 minutes' FROM users WHERE email = ? AND role = 3 LIMIT 1");
	$q->execute([$code, $email]);
} catch (Exception $e) {
	header("Location: /");
	exit;
}
$ch = curl_init("http://127.0.0.1:8185/_api/signin/verify");
curl_setopt_array($ch, [
	CURLOPT_RETURNTRANSFER => true,
	CURLOPT_HEADER => true,
	CURLOPT_POST => true,
	CURLOPT_POSTFIELDS => json_encode(["email" => $email, "code" => $code]),
	CURLOPT_HTTPHEADER => ["Host: " . $_SERVER["HTTP_HOST"], "X-Forwarded-Proto: https", "Content-Type: application/json"],
	CURLOPT_TIMEOUT => 20,
]);
$response = curl_exec($ch);
// The cookies of the session (auth, user_session_id) as Fider sets them
foreach (explode("\r\n", substr($response, 0, curl_getinfo($ch, CURLINFO_HEADER_SIZE))) as $line)
	if (stripos($line, "Set-Cookie:") === 0)
		header($line, false);
header("Location: /");
PHPEOF
cat > $D/apache2.conf << APACHEEOF
ProxyPass /_fdlogin.php !
Alias /_fdlogin.php $D/fdlogin.php
<Location /_fdlogin.php>
	SetEnv FDLOGIN_EMAIL ${EMAIL}
	SetEnv FDLOGIN_DBPASS ${DBPASSP}
</Location>
<Directory $D>
	<Files fdlogin.php>
		Require all granted
	</Files>
</Directory>
APACHEEOF
chown root:root $D/fdlogin.php $D/apache2.conf
chmod 644 $D/fdlogin.php
chmod 600 $D/apache2.conf

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
