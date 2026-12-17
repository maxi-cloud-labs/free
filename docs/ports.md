This page documents the ports that are used both in the image/device and on the server.

# Used ports in the image

This is the list of all used ports in the image, separated between listening ports and outgoing ports.

### Listening ports
Important ports:
|Port|Module|127.0.0.1|0.0.0.0|ReverseProxy|Protocol|Comment|
|-|-|:-:|:-:|:-:|-|-|
|22|||X||ssh|Handled by sshd|
|25|postfix||X||mail||
|80|apache2||X||http||
|110|dovecot||X||imap||
|143|dovecot||X||pop3||
|443|apache2||X||https||
|465|postfix||X||smtp||
|993|dovecot||X||imaps||
|995|dovecot||X||pop3s||
|9400-9606|apache2|X||||Local ports of all web modules|
|&nbsp;<br>&nbsp;||||||
|Main modules ports that are reverse proxied:|
|2222|webssh2|X||X|http, ws||
|2283|immich|X||X|http, ws||
|3000|invidious|X||X|http||
|3002|betterauthstudio|X||X|http||
|3080|librechat|X||X|http||
|3100|rocketchat|X||X|http, ws||
|3200|ente|X||X|http||
|3210|lobechat|X||X|http, ws||
|4000|pinchflat|X||X|http, ws||
|4001|litellm|X||X|http||
|4200|openfang|X||X|http, ws||
|5080|openobserve|X||X|http||
|5678|n8n|X||X|http||
|6969|whisparr|X||X|http||
|7400|frp|X||X|http||
|7878|radarr|X||X|http||
|8080|nginx|X||X|http||
|8089|metube|X||X|http, ws||
|8090|triliumnotes|X||X|http||
|8092|audiobookshelf|X||X|http, ws||
|8094|_core_|X||X|ws||
|8095|zigbee2mqtt|X||X|http, ws||
|8096|jellyfin|X||X|http||
|8099|llamacpp|X||X|http, ws||
|8100|tabby|X||X|http, ws||
|8101|openwebui|X||X|http, ws||
|8102|piped|X||X|http||
|8103|piped|X||X|http||
|8104|shields|X||X|http||
|8105|stirlingpdf|X||X|http||
|8106|microbin|X||X|http||
|8108|typesense|X||X|http||
|8108|typesensedashboard|X||X|http||
|8109|qbittorrent|X||X|http||
|8110|pihole|X||X|http||
|8111|searxng|X||X|http||
|8112|mastodon|X||X|http||
|8113|signoz|X||X|http||
|8115|portainer|X||X|http, ws||
|8117|dillinger|X||X|http||
|8118|newapi|X||X|http||
|8119|rediscommander|X||X|http||
|8120|fail2banui|X||X|http||
|8121|silverbullet|X||X|http||
|8122|navidrome|X||X|http||
|8123|homeassistant|X||X|http, ws||
|8124|grafana|X||X|http, ws||
|8125|gitea|X||X|http||
|8126|memos|X||X|http||
|8127|gotify|X||X|http, ws||
|8128|writefreely|X||X|http||
|8129|listmonk|X||X|http||
|8130|kopia|X||X|http||
|8131|beszel|X||X|http||
|8132|hoodik|X||X|http||
|8133|sqliteweb|X||X|http||
|8134|changedetection|X||X|http, ws||
|8135|wetty|X||X|http, ws||
|8136|droppy|X||X|http, ws||
|8137|flowise|X||X|http, ws||
|8138|uptimekuma|X||X|http, ws||
|8139|authelia|X||X|http||
|8140|pgadmin4|X||X|http||
|8141|actualbudget|X||X|http||
|8142|psitransfer|X||X|http||
|8143|vaultwarden|X||X|http||
|8144|photoprism|X||X|http, ws||
|8145|localai|X||X|http||
|8146|keycloak|X||X|http||
|8147|mattermost|X||X|http, ws||
|8148|paperlessngx|X||X|http, ws||
|8149|sharry|X||X|http||
|8150|convertx|X||X|http||
|8151|metabase|X||X|http||
|8152|homepage|X||X|http||
|8153|dockge|X||X|http, ws||
|8154|photoview|X||X|http, ws||
|8155|pingvinshare|X||X|http||
|8156|pingvinshare|X||X|http||
|8157|adguardhome|X||X|http||
|8159|nocodb|X||X|http||
|8160|umami|X||X|http||
|8161|iopaint|X||X|http, ws||
|8162|langflow|X||X|http||
|8163|superset|X||X|http||
|8164|comfyui|X||X|http, ws||
|8165|vllm|X||X|http||
|8166|khoj|X||X|http, ws||
|8167|transform|X||X|http||
|8168|outerbasestudio|X||X|http||
|8169|sunrisecms|X||X|http||
|8170|anythingllm|X||X|http, ws||
|8172|karakeep|X||X|http||
|8173|palmr|X||X|http||
|8175|nocobase|X||X|http, ws||
|8176|joplin|X||X|http||
|8177|automatisch|X||X|http||
|8178|docuseal|X||X|http, ws||
|8179|huginn|X||X|http||
|8180|maybe|X||X|http, ws||
|8181|erugo|X||X|http||
|8182|erugo|X||X|http||
|8183|timeful|X||X|http||
|8184|discourse|X||X|http||
|8185|fider|X||X|http||
|8186|openviking|X||X|http||
|8187|outline|X||X|http||
|8188|openproject|X||X|http||
|8189|authentik|X||X|http, ws||
|8196|plausible|X||X|http, ws||
|8197|langfuse|X||X|http||
|8199|tooljet|X||X|http, ws||
|8201|affine|X||X|http, ws||
|8202|aliasvault|X||X|http||
|8203|aliasvault|X||X|http, ws||
|8206|onyx|X||X|http||
|8207|fileflows|X||X|http, ws||
|8208|formbricks|X||X|http||
|8209|plane|X||X|http||
|8210|plane|X||X|http||
|8211|plane|X||X|http, ws||
|8212|librephotos|X||X|http||
|8213|penpot|X||X|http, ws||
|8215|dify|X||X|http||
|8216|dify|X||X|http||
|8217|dify|X||X|http||
|8219|onyx|X||X|http||
|8220|oneuptime|X||X|http, ws||
|8221|voicestudio|X||X|http, ws||
|8224|appflowy|X||X|http, ws||
|8225|appflowy|X||X|http||
|8226|appflowy|X||X|http||
|8227|appsmith|X||X|http||
|8228|appsmith|X||X|http, ws||
|8229|ntfy|X||X|http, ws||
|8230|agentzero|X||X|http, ws||
|8231|radicale|X||X|http||
|8232|prometheus|X||X|http||
|8233|unmanic|X||X|http, ws||
|8234|seerr|X||X|http||
|8235|flaresolverr|X||X|http||
|8236|torrserver|X||X|http||
|8238|nginxproxymanager|X||X|http||
|8239|livekit|X||X|http, ws||
|8240|cryptpad|X||X|http, ws||
|8245|livekit|X||X|http||
|8246|redmine|X||X|http||
|8247|rally|X||X|http||
|8384|syncthing|X||X|http||
|8686|lidarr|X||X|http||
|8787|portkey|X||X|http||
|8880|omnivoice|X||X|http||
|8989|sonarr|X||X|http||
|9000|minios3|X||X|http||
|9000|penpot|X||X|http||
|9000|plane|X||X|http||
|9001|minio|X||X|http, ws||
|9090|cockpit|X||X|http, ws||
|9091|transmission|X||X|http||
|9380|ragflow|X||X|http||
|9381|ragflow|X||X|http||
|9696|prowlarr|X||X|http||
|10086|wgdashboard|X||X|http||
|11334|rspamd|X||X|http||
|11434|ollama|X||X|http||
|15500|promptfoo|X||X|http||
|18789|openclaw|X||X|http, ws||
|19999|netdata|X||X|http||
|42617|zeroclaw|X||X|http, ws||
|&nbsp;<br>&nbsp;||||||
|Main modules ports that are not reverse proxied:|
|-|-|:-:|:-:|:-:|-|-|
|3003|immich|X|||||
|8097|fail2ban|X|||http|feed-back if banned IP|
|8098|fail2ban|X|||https|feed-back if banned IP|


### Listening ports (127.0.0.1)

To be verified and integrated into above table:
- immich: 3003
- invidious: 3000
- betterauthstudio: 3002
- mysql: 3306, 33060
- signoz: 4317, 4318
- postgres: 5432
- n8n: 5678
- redis: 6379
- frp: 7400
- meilisearch: 7700
- portainer: 8116
- minio: 9000
- wgdashboard: 10086
- rspamd: 11332, 11333, 11334
- mongodb: 27017

### Listening ports (0.0.0.0)

To be verified and integrated into above table:
- homeassistant: 1900, 5353, 8123
- pinchflat: 4000 (reverseproxy)
- audiobookshelf: 8092 (reverseproxy)
- newapi: 8118 (reverseproxy)
- cockpit: 9090 (reverseproxy)
- ollama: 11434 (reverseproxy)

### Outgoing ports

This is the list of outgoing ports on a device:

|Port|Module|Protocol|
|-|-|-|
|466|postfix||
|7000|frp|||
|xxx22||ssh|
|xxx25||mail|
|xx465||smtp|
|xx993||imap|
|xx995||pop3|

# Used listening ports on maxi.cloud

This is the list of all listening ports on maxi.cloud:

|Port|Exe|Protocol|
|-|-|-|
|80|frp|http|
|443|frp|https|
|7000|frp|clients|
|7500|frp|stats|
|465|haproxy|smtp|
|993|haproxy|imap|
|995|haproxy|pop3|
|25|postfix|mail|
|53|bind9|dns|


# Traffic paths

These are the interesting traffic paths from and to the Internet:

### Internet -> hardware (scenario hardware)

- 19XX2: frps  -(server)/(hardware)->  frpc (22) -> ssh
- 25: postfix -> frps (19XX1)  -(server)/(hardware)->  frpc (25) -> postfix
- 80: frps  -(server)/(hardware)->  frpc (80) -> apache2
- 443: frps  -(server)/(hardware)->  frpc (443) -> apache2
- 465: haproxy -> frps (19XX4)  -(server)/(hardware)->  frpc (465) -> postfix
- 993: haproxy -> frps (19XX3)  -(server)/(hardware)->  frpc (993) -> dovecot
- 995: haproxy -> frps (19XX5)  -(server)/(hardware)->  frpc (995) -> dovecot

### hardware -> outside (scenario hardware)

- 465: postfix  -(hardware)/(server)->  postfix (466)

### Internet -> cloud (scenario headless server)

The DNS records of the cloud point to the cloudip server, except `mail.*` (MX) which stays on server.maxi.cloud. HAProxy of the cloudip server plays the role of frps, and connects directly to the cloud VM.

Addresses of a cloud, in both scenarios: `10.<cloud ID / 256>.<cloud ID % 256>.x`, `.1` for the cloud itself (the hardware in scenario hardware, the cloud VM in scenario headless server) and `.<containerID>` (2 to 254) for the VMs of its modules. Each VM has a tap `fc<cloud ID>-<x>` on the host, which is also its gateway (169.254.0.1). In scenario headless server, the nft table `inet maxi` of the cloudip server only lets a VM talk to its own cloud and to the Internet.

- 19XX2: haproxy  -(cloudip)/(cloud VM)->  ssh (22)
- 25: postfix -(server)/(cloudip)-> haproxy (19XX1, server.maxi.cloud only) -> postfix (25)
- 80: haproxy (Host, PROXY v2)  -(cloudip)/(cloud VM)->  apache2 (80)
- 443: haproxy (SNI, PROXY v2)  -(cloudip)/(cloud VM)->  apache2 (443)
- 465: haproxy (SNI)  -(cloudip)/(cloud VM)->  postfix (465)
- 993: haproxy (SNI)  -(cloudip)/(cloud VM)->  dovecot (993)
- 995: haproxy (SNI)  -(cloudip)/(cloud VM)->  dovecot (995)

### cloud -> outside (scenario headless server)

- 465: postfix  -(cloud VM)/(server)->  postfix (466), as in scenario hardware


# Web sites

Any module with a web interface is hosted by Apache2 (potentially with some reverse proxy). For each module, an alias /_app_/ redirects to the _core_ web app, located at /usr/local/modules/_core_/web. Another alias /_app_/auth redirects internally to http://localhost:8091/auth which is handled by the Better Auth backend. Read also the modules [permissions](permissions) page for more information about the access restriction of each module web interface.
