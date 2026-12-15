#!/bin/sh

if [ "$(id -u)" = "0" ]; then
	echo "You should not be root"
	exit 0
fi

echo "#Reset openclaw##################"
PRIMARY="$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json).maxi.cloud"
AIKEY=$(jq -r ".ai.keys._server_" /disk/admin/modules/_config_/_core_.json)
TOKEN=$(tr -dc 'a-f0-9' < /dev/urandom | head -c 32)
systemctl stop openclaw.service
rm -rf /disk/admin/modules/openclaw
mkdir /disk/admin/modules/openclaw
mkdir /disk/admin/modules/openclaw/agents
mkdir /disk/admin/modules/openclaw/workspace
cat > /disk/admin/modules/openclaw/openclaw.json << EOF
{
  "update": {
    "checkOnStart": false
  },
  "meta": {
    "lastTouchedVersion": "2026.2.6-3",
    "lastTouchedAt": "2026-02-08T11:20:51.218Z"
  },
  "agents": {
    "defaults": {
      "workspace": "/disk/admin/modules/openclaw/workspace",
      "maxConcurrent": 4,
      "subagents": {
        "maxConcurrent": 8
      },
      "models": {
        "server/_mcp_": {}
      }
    }
  },
  "commands": {
    "native": "auto",
    "nativeSkills": "auto"
  },
  "messages": {
    "ackReactionScope": "group-mentions"
  },
  "gateway": {
    "mode": "local",
    "auth": {
      "mode": "token",
      "token": "${TOKEN}"
    },
    "port": 18789,
    "bind": "loopback",
    "trustedProxies": ["127.0.0.1", "::1"],
    "controlUi": {
        "dangerouslyDisableDeviceAuth": true,
        "allowedOrigins": [
            "https://openclaw.${PRIMARY}"
        ]
    },
    "tailscale": {
      "mode": "off",
      "resetOnExit": false
    }
  },
  "models": {
    "providers": {
      "server": {
        "api": "openai-completions",
        "baseUrl": "https://aiproxy.maxi.cloud/v1",
        "apiKey": "${AIKEY}",
        "models": [ {
          "id": "_mcp_",
          "name": "ServerMCP",
          "contextWindow": 131072
        } ]
      }
    }
  },
  "wizard": {
    "lastRunAt": "2026-02-08T11:20:51.212Z",
    "lastRunVersion": "2026.2.6-3",
    "lastRunCommand": "onboard",
    "lastRunMode": "local"
  }
}
EOF
systemctl start openclaw.service
systemctl enable openclaw.service

echo "{\"token\":\"${TOKEN}\"}" > /disk/admin/modules/_config_/openclaw.json

# Automatic login of the admin: the Control UI sends the gateway token over its WebSocket (no form for mod_app) but takes
# it from the URL fragment (#token=, kept in its settings, removed from the address bar, never sent to a server).
# /_oclogin.php (the homepage, Apache config of the json) redirects there when mod_app has set Remote-User (the admin only)
cat > /disk/admin/modules/openclaw/oclogin.php << 'PHPEOF'
<?php
header("Cache-Control: no-store");
$config = json_decode(@file_get_contents("/disk/admin/modules/_config_/openclaw.json"), true);
$token = $config["token"] ?? "";
if (empty($_SERVER["HTTP_REMOTE_USER"]) || $token === "") {
	header("Location: /");
	exit;
}
// This page isn't proxied: a hibernated OpenClaw gets no 503 wake from Apache. The starting page of the wake chain (as its
// ErrorDocument) wakes it and reloads this page every 3 s until it is ready
$ch = curl_init("http://127.0.0.1:18789/healthz");
curl_setopt_array($ch, [CURLOPT_RETURNTRANSFER => true, CURLOPT_TIMEOUT => 3]);
curl_exec($ch);
if (curl_getinfo($ch, CURLINFO_RESPONSE_CODE) != 200) {
	$_GET["m"] = "openclaw";
	$_SERVER["REDIRECT_STATUS"] = "503";
	include "/usr/local/modules/apache2/pages/starting.php";
	exit;
}
header("Location: /#token=" . rawurlencode($token));
PHPEOF

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
