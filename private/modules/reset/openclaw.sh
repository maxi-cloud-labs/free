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

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
