#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset cryptpad##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
PRIMARY="${CLOUDNAME}.maxi.cloud"
# Two origins: the main one (keys, login) and the sandbox of the editors (ServerAlias of apache2.conf, same vhost and port)
HOST="cryptpad.${PRIMARY}"
SANDBOX="cryptpadsandbox.${PRIMARY}"
PASSWD=$(pwgen -s 16 1)
# The install token makes the first account the admin (/install/), 64 hex characters as scripts/install.js
TOKEN=$(openssl rand -hex 32)
D=/disk/admin/modules/cryptpad
M=/usr/local/modules/cryptpad

systemctl stop cryptpad.service
rm -rf $D
mkdir -p $D/data/decrees $D/customize $D/web

cat > $D/config.js << EOF
module.exports = {
	adminKeys: [],
	filePath: "$D/datastore/",
	archivePath: "$D/data/archive",
	pinPath: "$D/data/pins",
	taskPath: "$D/data/tasks",
	blockPath: "$D/block",
	blobPath: "$D/blob",
	blobStagingPath: "$D/data/blobstage",
	decreePath: "$D/data/decrees",
	logPath: "$D/data/logs",
	// Relative by default (to the read-only install folder): the challenges of the logins, the logo of the instance
	base: "$D/data",
	challengePath: "$D/data/challenges",
	logoPath: "$D/data/logo",
	logToStdout: true,
	logLevel: "info",
	logFeedback: false,
	// One worker per node type: the Pi's RAM
	maxWorkers: { "core": 1, "storage": 1, "storage-http": 1, "http": 1 },
	installMethod: "maxi"
};
EOF
# One node of each type on 127.0.0.1, no httpSafePort (the sandbox is another name, not another port)
cat > $D/infra.js << EOF
module.exports = {
	"public": {
		origin: "https://${HOST}",
		sandboxOrigin: "https://${SANDBOX}",
		httpHost: "127.0.0.1",
		httpPort: 8240
	},
	"front": [ { host: "127.0.0.1", port: 8241 } ],
	"core": [ { host: "127.0.0.1", port: 8242 } ],
	"storage": [ { host: "127.0.0.1", port: 8243, wsPort: 8244 } ]
};
EOF
echo "[\"ADD_INSTALL_TOKEN\",[\"${TOKEN}\"],\"\",$(date +%s)000]" > $D/data/decrees/decree.ndjson
chown -R admin:admin $D

# The pages of the apps with their opengraph URLs (origin of infra.js), into customize (a symlink to $D/customize)
su admin -s /bin/sh -c "cd $M && CRYPTPAD_CONFIG=$D/config.js CRYPTPAD_CONFIG_INFRA=$D/infra.js /usr/local/bin/node scripts/build.js > /dev/null" || echo "cryptpad: build failed"

# Autologin of the admin: the password is the encryption key (scrypt in the browser), so no form placeholder of mod_app.
# pre-loading.js (every page of the main origin) loads /_cplogin.js on /, /login/ and /install/. It asks /_cplogin.php,
# which answers the credentials only when mod_app set Remote-User (the admin, autologin on), on the main origin only (a
# script of the sandbox never gets them), with the install token until the first admin exists
cp $M/customize.dist/pre-loading.js $D/customize/pre-loading.js
cat >> $D/customize/pre-loading.js << 'EOF'

// mAxI autologin of the admin
(function () {
	if (!/^\/(login\/|install\/)?$/.test(location.pathname))
		return void sessionStorage.removeItem("maxiLogin");
	var s = document.createElement("script");
	s.src = "/_cplogin.js";
	document.head.appendChild(s);
})();
EOF
chown admin:admin $D/customize/pre-loading.js

cat > $D/web/cplogin.js << 'EOF'
// Fills and submits the login form (or the install form of the first admin), at most once per 30 s
(function () {
	var path = location.pathname;
	// One try per 30 s (a wrong password doesn't loop), a reload after it tries again (a slow first load, the user gave up)
	if (localStorage.Block_hash || localStorage.User_hash || Date.now() - Number(sessionStorage.maxiLogin || 0) < 30000)
		return;
	fetch("/_cplogin.php", { credentials: "same-origin", cache: "no-store" }).then(function (r) {
		return r.json();
	}).then(function (c) {
		if (!c.name)
			return;
		if (c.token && path !== "/install/")
			return void location.replace("/install/");
		if (!c.token && path !== "/login/")
			return void location.replace("/login/");
		// The page scripts (requirejs) bind the buttons after the form is shown: a click before is lost, so click again every 3 s
		// until the next step shows (confirmation dialog, loading screen, another page)
		// Never a native submission of the form (a GET with the password in the URL) before the page scripts handle the click
		document.addEventListener("submit", function (e) {
			e.preventDefault();
		}, true);
		var n = 0;
		var clicked = -6;
		var t = setInterval(function () {
			if (++n > 120)
				return clearInterval(t);
			if (path === "/login/") {
				var name = document.querySelector("#name");
				var pass = document.querySelector("#password");
				var button = document.querySelector("button.login");
				if (!name || !pass || !button || n - clicked < 6 || document.querySelector("#cp-loading"))
					return;
				clicked = n;
				sessionStorage.maxiLogin = Date.now();
				name.value = c.name;
				pass.value = c.password;
				button.click();
				return;
			}
			// The form keeps its class hidden once shown (visibility by offsetParent), then a confirmation dialog follows the click
			var form = document.querySelector("#userForm");
			var ok = document.querySelector("button.btn-confirm");
			if (ok) {
				clearInterval(t);
				ok.click();
			} else if (form && form.offsetParent !== null && n - clicked >= 6) {
				clicked = n;
				sessionStorage.maxiLogin = Date.now();
				document.querySelector("#installtoken").value = c.token;
				document.querySelector("#username").value = c.name;
				document.querySelector("#password").value = c.password;
				document.querySelector("#password-confirm").value = c.password;
				document.querySelector("button#register").click();
			}
		}, 500);
	}).catch(function () {});
})();
EOF
cat > $D/web/cplogin.php << 'EOF'
<?php
header("Content-Type: application/json");
header("Cache-Control: no-store");
if (empty($_SERVER["HTTP_REMOTE_USER"]) || empty($_SERVER["CPLOGIN_PASSWORD"]) || $_SERVER["HTTP_HOST"] !== $_SERVER["CPLOGIN_HOST"]) {
	echo "{}";
	exit;
}
$out = ["name" => $_SERVER["HTTP_REMOTE_USER"], "password" => $_SERVER["CPLOGIN_PASSWORD"]];
// The install token until the decree of the first admin (ADD_FIRST_ADMIN, the RPC, is stored as ADD_ADMIN_KEY)
$decrees = @file_get_contents("/disk/admin/modules/cryptpad/data/decrees/decree.ndjson");
if ($decrees !== false && strpos($decrees, "ADD_ADMIN_KEY") === false)
	$out["token"] = $_SERVER["CPLOGIN_TOKEN"];
echo json_encode($out);
EOF
# CryptPad takes one main and one sandbox origin: the other names of the vhost (short name, custom domain, IP:port)
# are sent to the main one
HOSTRE=$(echo "$HOST" | sed 's/\./\\./g')
SANDBOXRE=$(echo "$SANDBOX" | sed 's/\./\\./g')
# The sandbox name is declared here, not as the alias of the json: the client links a module to its first alias. A page
# opened as the top window on the sandbox (a bookmark, the history) goes to the main name: CryptPad refuses it there and
# _cplogin.php answers the main name only. Its iframes (Sec-Fetch-Dest iframe) stay
cat > $D/apache2.conf << APACHEEOF
ServerAlias ${SANDBOX}
RewriteCond %{HTTP_HOST} !^(${HOSTRE}|${SANDBOXRE})$ [NC]
RewriteRule ^/?(.*) https://${HOST}/\$1 [R=302,L]
RewriteCond %{HTTP_HOST} ^${SANDBOXRE}$ [NC]
RewriteCond %{HTTP:Sec-Fetch-Dest} =document
RewriteRule ^/?(.*) https://${HOST}/\$1 [R=302,L]
# As the nginx example of the project: the sandbox reads the blocks (login) and blobs of the main origin with credentials
Header always set Access-Control-Allow-Credentials "true" "expr=%{HTTP:Origin} == 'https://${SANDBOX}'"
ProxyPass /_cplogin.js !
ProxyPass /_cplogin.php !
Alias /_cplogin.js $D/web/cplogin.js
Alias /_cplogin.php $D/web/cplogin.php
<Location /_cplogin.php>
	SetEnv CPLOGIN_HOST ${HOST}
	SetEnv CPLOGIN_PASSWORD ${PASSWD}
	SetEnv CPLOGIN_TOKEN ${TOKEN}
</Location>
<Directory $D/web>
	<Files cplogin.*>
		Require all granted
	</Files>
</Directory>
APACHEEOF
chown -R root:root $D/web $D/apache2.conf
chmod 644 $D/web/cplogin.js $D/web/cplogin.php
chmod 600 $D/apache2.conf

echo "{\"username\":\"${CLOUDNAME}\",\"password\":\"${PASSWD}\"}" > /disk/admin/modules/_config_/cryptpad.json
chown admin:admin /disk/admin/modules/_config_/cryptpad.json
chmod 600 /disk/admin/modules/_config_/cryptpad.json

systemctl start cryptpad.service
systemctl enable cryptpad.service

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
