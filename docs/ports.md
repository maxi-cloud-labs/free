This page documents the ports that are used both in the image/device and on the server.

# Used ports in the image

This is the list of all used ports in the image, separated between listening ports and outgoing ports.

### Listening ports

Sources: `reverseProxy`/`localPort` of each app json in `private/modules`, the ports set in `private/modules/services/*.service` and `private/modules/reset/*.sh`, and `ss -ltnup` on the Pi5 image (2026-12-17). Apps in a container (Firecracker/gVisor) listen on the same ports inside their VM, at `10.<cloud ID / 256>.<cloud ID % 256>.<containerID>` instead of 127.0.0.1.

Important ports:
|Port|App|127.0.0.1|0.0.0.0|Reverse proxied|Protocol|Comment|
|-|-|:-:|:-:|:-:|-|-|
|**22**|||✅||ssh|Handled by sshd|
|**25**|Postfix||✅||smtp||
|**80**|[Apache HTTP Server](https://github.com/apache/httpd)||✅||http||
|**110**|[Dovecot](https://github.com/dovecot/core)||✅||pop3||
|**143**|[Dovecot](https://github.com/dovecot/core)||✅||imap||
|**443**|[Apache HTTP Server](https://github.com/apache/httpd)||✅||https||
|**465**|Postfix||✅||smtps||
|**993**|[Dovecot](https://github.com/dovecot/core)||✅||imaps||
|**995**|[Dovecot](https://github.com/dovecot/core)||✅||pop3s||
|**8091**|[_Core_](https://github.com/maxi-cloud-labs/free)|✅||✅|http|Better Auth backend (/_app_/auth)|
|9400-9608|[Apache HTTP Server](https://github.com/apache/httpd)||✅|||Local ports of all web apps (`localPort`, 9607 = cryptpad sandbox), reachable from the LAN|

Main apps ports that are reverse proxied:
|Port|App|127.0.0.1|0.0.0.0|Reverse proxied|Protocol|Comment|
|-|-|:-:|:-:|:-:|-|-|
|**2222**|[WebSSH2](https://github.com/billchurch/webssh2)|✅||✅|http, ws||
|**2283**|[Immich](https://github.com/immich-app/immich)|✅||✅|http, ws||
|**3000**|[Invidious](https://github.com/iv-org/invidious)|✅||✅|http||
|**3002**|[Better Auth Studio](https://github.com/Kinfe123/better-auth-studio)|✅||✅|http||
|**3080**|[LibreChat](https://github.com/LibreChat-AI/LibreChat)|✅||✅|http||
|**3100**|[Rocket.Chat](https://github.com/RocketChat/Rocket.Chat)|✅||✅|http, ws||
|**3200**|[Ente](https://github.com/ente/ente)|✅||✅|http||
|**3210**|[Lobe Chat](https://github.com/lobehub/lobehub)|✅||✅|http, ws||
|**4000**|[Pinchflat](https://github.com/kieraneglin/pinchflat)||✅|✅|http, ws|Phoenix default bind, to verify|
|**4001**|[LiteLLM](https://github.com/BerriAI/litellm)|✅||✅|http||
|**4200**|[OpenFang](https://github.com/RightNow-AI/openfang)|✅||✅|http, ws||
|**5080**|[OpenObserve](https://github.com/openobserve/openobserve)|✅||✅|http||
|**5678**|[n8n](https://github.com/n8n-io/n8n)|✅||✅|http||
|**6969**|[Whisparr](https://github.com/Whisparr/Whisparr)|✅||✅|http||
|**7400**|[frp](https://github.com/fatedier/frp)|✅||✅|http||
|**7878**|[Radarr](https://github.com/Radarr/Radarr)|✅||✅|http||
|**8080**|[NGINX](https://github.com/nginx/nginx)|✅||✅|http||
|**8089**|[MeTube](https://github.com/alexta69/metube)|✅||✅|http, ws||
|**8090**|[Trilium Notes](https://github.com/TriliumNext/Trilium)|✅||✅|http||
|**8092**|[Audiobookshelf](https://github.com/advplyr/audiobookshelf)|✅||✅|http, ws||
|**8094**|[_Core_](https://github.com/maxi-cloud-labs/free)|✅||✅|ws|Websocket between the client app and better-auth|
|**8095**|[Zigbee2MQTT](https://github.com/Koenkk/zigbee2mqtt)|✅||✅|http, ws||
|**8096**|[Jellyfin](https://github.com/jellyfin/jellyfin)|✅||✅|http||
|**8099**|[llama.cpp](https://github.com/ggml-org/llama.cpp)|✅||✅|http, ws||
|**8100**|[Tabby](https://github.com/TabbyML/tabby)|✅||✅|http, ws||
|**8101**|[Open WebUI](https://github.com/open-webui/open-webui)|✅||✅|http, ws||
|**8102**|[Piped](https://github.com/TeamPiped/Piped)|✅||✅|http||
|**8103**|[Piped](https://github.com/TeamPiped/Piped)|✅||✅|http||
|**8104**|[Shields.io](https://github.com/badges/shields)|✅||✅|http||
|**8105**|[Stirling-PDF](https://github.com/Stirling-Tools/Stirling-PDF)|✅||✅|http||
|**8106**|[MicroBin](https://github.com/szabodanika/microbin)|✅||✅|http||
|**8108**|[Typesense](https://github.com/typesense/typesense)|✅||✅|http||
|**8108**|[Typesense Dashboard](https://github.com/bfritscher/typesense-dashboard)|✅||✅|http||
|**8109**|[qBittorrent](https://github.com/qbittorrent/qBittorrent)|✅||✅|http||
|**8110**|[Pi-hole](https://github.com/pi-hole/pi-hole)||✅|✅|http|pihole-FTL binds all interfaces|
|**8111**|[SearXNG](https://github.com/searxng/searxng)|✅||✅|http||
|**8112**|[Mastodon](https://github.com/mastodon/mastodon)|✅||✅|http||
|**8113**|[SigNoz](https://github.com/SigNoz/signoz)|✅||✅|http||
|**8115**|[Portainer](https://github.com/portainer/portainer)|✅||✅|http, ws||
|**8117**|[Dillinger](https://github.com/joemccann/dillinger)|✅||✅|http||
|**8118**|[New API](https://github.com/QuantumNous/new-api)||✅|✅|http|Only --port given, to verify|
|**8119**|[Redis Commander](https://github.com/joeferner/redis-commander)|✅||✅|http||
|**8120**|[Fail2Ban UI](https://github.com/swissmakers/fail2ban-ui)|✅||✅|http||
|**8121**|[SilverBullet](https://github.com/silverbulletmd/silverbullet)|✅||✅|http||
|**8122**|[Navidrome](https://github.com/navidrome/navidrome)|✅||✅|http||
|**8123**|[Home Assistant](https://github.com/home-assistant/core)||✅|✅|http, ws|Default server_host, to verify|
|**8124**|[Grafana](https://github.com/grafana/grafana)|✅||✅|http, ws||
|**8125**|[Gitea](https://github.com/go-gitea/gitea)|✅||✅|http|Conflicts with the statsd port of netdata (see below)|
|**8126**|[Memos](https://github.com/usememos/memos)|✅||✅|http||
|**8127**|[Gotify](https://github.com/gotify/server)|✅||✅|http, ws||
|**8128**|[WriteFreely](https://github.com/writefreely/writefreely)|✅||✅|http||
|**8129**|[listmonk](https://github.com/knadh/listmonk)|✅||✅|http||
|**8130**|[Kopia](https://github.com/kopia/kopia)|✅||✅|http||
|**8131**|[Beszel](https://github.com/henrygd/beszel)|✅||✅|http||
|**8132**|[Hoodik](https://github.com/hudikhq/hoodik)|✅||✅|http||
|**8133**|[sqlite-web](https://github.com/coleifer/sqlite-web)|✅||✅|http||
|**8134**|[changedetection.io](https://github.com/dgtlmoon/changedetection.io)|✅||✅|http, ws||
|**8135**|[WeTTY](https://github.com/butlerx/wetty)|✅||✅|http, ws||
|**8136**|[droppy](https://github.com/droppyjs/droppy)|✅||✅|http, ws||
|**8137**|[Flowise](https://github.com/FlowiseAI/Flowise)|✅||✅|http, ws||
|**8138**|[Uptime Kuma](https://github.com/louislam/uptime-kuma)|✅||✅|http, ws||
|**8139**|[Authelia](https://github.com/authelia/authelia)|✅||✅|http||
|**8140**|[pgAdmin 4](https://github.com/pgadmin-org/pgadmin4)|✅||✅|http||
|**8141**|[Actual Budget](https://github.com/actualbudget/actual)|✅||✅|http||
|**8142**|[PsiTransfer](https://github.com/psi-4ward/psitransfer)|✅||✅|http||
|**8143**|[Vaultwarden](https://github.com/dani-garcia/vaultwarden)|✅||✅|http||
|**8144**|[PhotoPrism](https://github.com/photoprism/photoprism)|✅||✅|http, ws||
|**8145**|[LocalAI](https://github.com/mudler/LocalAI)|✅||✅|http||
|**8146**|[Keycloak](https://github.com/keycloak/keycloak)|✅||✅|http||
|**8147**|[Mattermost](https://github.com/mattermost/mattermost)|✅||✅|http, ws||
|**8148**|[Paperless-ngx](https://github.com/paperless-ngx/paperless-ngx)|✅||✅|http, ws||
|**8149**|[Sharry](https://github.com/eikek/sharry)|✅||✅|http||
|**8150**|[ConvertX](https://github.com/C4illin/ConvertX)|✅||✅|http||
|**8151**|[Metabase](https://github.com/metabase/metabase)|✅||✅|http||
|**8152**|[Homepage](https://github.com/gethomepage/homepage)|✅||✅|http||
|**8153**|[Dockge](https://github.com/louislam/dockge)|✅||✅|http, ws||
|**8154**|[Photoview](https://github.com/photoview/photoview)|✅||✅|http, ws||
|**8155**|[Pingvin Share](https://github.com/stonith404/pingvin-share)|✅||✅|http||
|**8156**|[Pingvin Share](https://github.com/stonith404/pingvin-share)|✅||✅|http||
|**8157**|[AdGuard Home](https://github.com/AdguardTeam/AdGuardHome)|✅||✅|http||
|**8159**|[NocoDB](https://github.com/nocodb/nocodb)|✅||✅|http||
|**8160**|[Umami](https://github.com/umami-software/umami)|✅||✅|http||
|**8161**|[IOPaint](https://github.com/Sanster/IOPaint)|✅||✅|http, ws||
|**8162**|[Langflow](https://github.com/langflow-ai/langflow)|✅||✅|http||
|**8163**|[Superset](https://github.com/apache/superset)|✅||✅|http||
|**8164**|[ComfyUI](https://github.com/Comfy-Org/ComfyUI)|✅||✅|http, ws||
|**8165**|[vLLM](https://github.com/vllm-project/vllm)|✅||✅|http||
|**8166**|[Khoj](https://github.com/khoj-ai/khoj)|✅||✅|http, ws||
|**8167**|[Transform](https://github.com/ritz078/transform)|✅||✅|http||
|**8168**|[Outerbase Studio](https://github.com/outerbase/studio)|✅||✅|http||
|**8169**|[Sunrise CMS](https://github.com/cityssm/sunrise-cms)|✅||✅|http||
|**8170**|[AnythingLLM](https://github.com/Mintplex-Labs/anything-llm)|✅||✅|http, ws||
|**8172**|[Karakeep](https://github.com/karakeep-app/karakeep)|✅||✅|http||
|**8173**|[Palmr](https://github.com/kyantech/Palmr)|✅||✅|http||
|**8175**|[NocoBase](https://github.com/nocobase/nocobase)|✅||✅|http, ws||
|**8176**|[Joplin](https://github.com/laurent22/joplin)|✅||✅|http||
|**8177**|[Automatisch](https://github.com/automatisch/automatisch)|✅||✅|http||
|**8178**|[DocuSeal](https://github.com/docusealco/docuseal)|✅||✅|http, ws||
|**8179**|[Huginn](https://github.com/huginn/huginn)|✅||✅|http||
|**8180**|[Maybe](https://github.com/maybe-finance/maybe)|✅||✅|http, ws||
|**8181**|[Erugo](https://github.com/ErugoOSS/Erugo)|✅||✅|http||
|**8182**|[Erugo](https://github.com/ErugoOSS/Erugo)|✅||✅|http||
|**8183**|[Timeful](https://github.com/schej-it/timeful)|✅||✅|http||
|**8184**|[Discourse](https://github.com/discourse/discourse)|✅||✅|http||
|**8185**|[Fider](https://github.com/getfider/fider)|✅||✅|http||
|**8186**|[OpenViking](https://github.com/volcengine/OpenViking)|✅||✅|http||
|**8187**|[Outline](https://github.com/outline/outline)|✅||✅|http||
|**8188**|[OpenProject](https://github.com/opf/openproject)|✅||✅|http||
|**8189**|[authentik](https://github.com/goauthentik/authentik)|✅||✅|http, ws||
|**8196**|[Plausible Analytics](https://github.com/plausible/analytics)|✅||✅|http, ws||
|**8197**|[Langfuse](https://github.com/langfuse/langfuse)|✅||✅|http||
|**8199**|[ToolJet](https://github.com/ToolJet/ToolJet)|✅||✅|http, ws||
|**8201**|[AFFiNE](https://github.com/toeverything/AFFiNE)|✅||✅|http, ws||
|**8202**|[AliasVault](https://github.com/aliasvault/aliasvault)|✅||✅|http||
|**8203**|[AliasVault](https://github.com/aliasvault/aliasvault)|✅||✅|http, ws||
|**8206**|[Onyx](https://github.com/onyx-dot-app/onyx)|✅||✅|http||
|**8207**|FileFlows|✅||✅|http, ws||
|**8208**|[Formbricks](https://github.com/formbricks/formbricks)|✅||✅|http||
|**8209**|[Plane](https://github.com/makeplane/plane)|✅||✅|http||
|**8210**|[Plane](https://github.com/makeplane/plane)|✅||✅|http||
|**8211**|[Plane](https://github.com/makeplane/plane)|✅||✅|http, ws||
|**8212**|[LibrePhotos](https://github.com/LibrePhotos/librephotos)|✅||✅|http||
|**8213**|[Penpot](https://github.com/penpot/penpot)|✅||✅|http, ws||
|**8215**|[Dify](https://github.com/langgenius/dify)|✅||✅|http||
|**8216**|[Dify](https://github.com/langgenius/dify)|✅||✅|http||
|**8217**|[Dify](https://github.com/langgenius/dify)|✅||✅|http||
|**8219**|[Onyx](https://github.com/onyx-dot-app/onyx)|✅||✅|http||
|**8220**|[OneUptime](https://github.com/OneUptime/oneuptime)|✅||✅|http, ws||
|**8221**|[VoiceStudio](https://github.com/debpalash/VoiceStudio)|✅||✅|http, ws||
|**8224**|[AppFlowy](https://github.com/AppFlowy-IO/AppFlowy)|✅||✅|http, ws||
|**8225**|[AppFlowy](https://github.com/AppFlowy-IO/AppFlowy)|✅||✅|http||
|**8226**|[AppFlowy](https://github.com/AppFlowy-IO/AppFlowy)|✅||✅|http||
|**8227**|[Appsmith](https://github.com/appsmithorg/appsmith)|✅||✅|http||
|**8228**|[Appsmith](https://github.com/appsmithorg/appsmith)|✅||✅|http, ws||
|**8229**|[ntfy](https://github.com/binwiederhier/ntfy)|✅||✅|http, ws||
|**8230**|[Agent Zero](https://github.com/agent0ai/agent-zero)|✅||✅|http, ws||
|**8231**|[Radicale](https://github.com/Kozea/Radicale)|✅||✅|http||
|**8232**|[Prometheus](https://github.com/prometheus/prometheus)|✅||✅|http||
|**8233**|[Unmanic](https://github.com/Unmanic/unmanic)|✅||✅|http, ws||
|**8234**|[Seerr](https://github.com/seerr-team/seerr)|✅||✅|http||
|**8235**|[FlareSolverr](https://github.com/FlareSolverr/FlareSolverr)|✅||✅|http||
|**8236**|[TorrServer](https://github.com/YouROK/TorrServer)|✅||✅|http||
|**8238**|[Nginx Proxy Manager](https://github.com/NginxProxyManager/nginx-proxy-manager)|✅||✅|http||
|**8239**|[LiveKit](https://github.com/livekit/livekit)|✅||✅|http, ws||
|**8240**|[CryptPad](https://github.com/cryptpad/cryptpad)|✅||✅|http, ws||
|**8245**|[LiveKit](https://github.com/livekit/livekit)|✅||✅|http||
|**8246**|[Redmine](https://github.com/redmine/redmine)|✅||✅|http||
|**8247**|[Rallly](https://github.com/lukevella/rallly)|✅||✅|http|Binds localhost (::1)|
|**8250**|[Kong](https://github.com/Kong/kong)|✅||✅|http|Admin API (/api/)|
|**8251**|[Kong](https://github.com/Kong/kong)|✅||✅|http|Kong Manager|
|**8384**|[Syncthing](https://github.com/syncthing/syncthing)|✅||✅|http||
|**8686**|[Lidarr](https://github.com/Lidarr/Lidarr)|✅||✅|http||
|**8787**|[Portkey](https://github.com/portkey-ai/gateway)|✅||✅|http||
|**8880**|[OmniVoice](https://github.com/k2-fsa/OmniVoice)|✅||✅|http||
|**8989**|[Sonarr](https://github.com/Sonarr/Sonarr)|✅||✅|http||
|**9000**|MinIO S3||✅|✅|http|S3 API of minio, binds all interfaces|
|**9000**|[Penpot](https://github.com/penpot/penpot)|✅||✅|http||
|**9000**|[Plane](https://github.com/makeplane/plane)|✅||✅|http||
|**9001**|[MinIO](https://github.com/minio/minio)|✅||✅|http, ws||
|**9090**|[Cockpit](https://github.com/cockpit-project/cockpit)||✅|✅|http, ws|cockpit.socket (systemd) on all interfaces|
|**9091**|[Transmission](https://github.com/transmission/transmission)|✅||✅|http||
|**9380**|[RAGFlow](https://github.com/infiniflow/ragflow)|✅||✅|http||
|**9381**|[RAGFlow](https://github.com/infiniflow/ragflow)|✅||✅|http||
|**9696**|[Prowlarr](https://github.com/Prowlarr/Prowlarr)|✅||✅|http||
|**10086**|[WGDashboard](https://github.com/WGDashboard/WGDashboard)|✅||✅|http||
|**11334**|[Rspamd](https://github.com/rspamd/rspamd)|✅||✅|http||
|**11434**|[Ollama](https://github.com/ollama/ollama)|✅||✅|http||
|**15500**|[Promptfoo](https://github.com/promptfoo/promptfoo)|✅||✅|http||
|**18789**|[OpenClaw](https://github.com/openclaw/openclaw)|✅||✅|http, ws||
|**19999**|[Netdata](https://github.com/netdata/netdata)|✅||✅|http||
|**42617**|[ZeroClaw](https://github.com/zeroclaw-labs/zeroclaw)|✅||✅|http, ws||

Other apps ports (not reverse proxied):
|Port|App|127.0.0.1|0.0.0.0|Reverse proxied|Protocol|Comment|
|-|-|:-:|:-:|:-:|-|-|
|**123**|[Pi-hole](https://github.com/pi-hole/pi-hole)||✅||ntp (udp)|NTP server of pihole-FTL|
|**1883**|[Mosquitto](https://github.com/eclipse-mosquitto/mosquitto)|✅|||mqtt|Used by zigbee2mqtt and homeassistant|
|**1900**|[Home Assistant](https://github.com/home-assistant/core)||✅||ssdp (udp)|Discovery, to verify|
|**3003**|[Immich](https://github.com/immich-app/immich)|✅|||http|immich-machinelearning|
|**3306**|[MySQL](https://github.com/mysql/mysql-server)|✅|||mysql||
|**4222**|[RAGFlow](https://github.com/infiniflow/ragflow)|✅|||nats||
|**4317**|[Netdata](https://github.com/netdata/netdata)|✅|||otlp|otel-plugin of netdata|
|**4369**|[Elixir](https://github.com/elixir-lang/elixir)||✅||epmd|Erlang port mapper (epmd.service)|
|**5003**|[Dify](https://github.com/langgenius/dify)|✅|||http|Plugin remote installing|
|**5335**|[AdGuard Home](https://github.com/AdguardTeam/AdGuardHome)|✅|||dns (tcp, udp)|Port 53 is left to the system resolver|
|**5336**|[Pi-hole](https://github.com/pi-hole/pi-hole)|✅|||dns (tcp, udp)|Port 53 is left to the system resolver|
|**5353**|avahi||✅||mdns (udp)|Also opened by torrserver and homeassistant|
|**5432**|[PostgreSQL](https://github.com/postgres/postgres)|✅|||postgresql||
|**6063**|[Penpot](https://github.com/penpot/penpot)|✅|||prepl|Only during the reset (admin creation)|
|**6379**|[Redis](https://github.com/redis/redis)|✅|||redis|DB numbers per module listed in private/notes/progress.md|
|**6771**|[qBittorrent](https://github.com/qbittorrent/qBittorrent), [Transmission](https://github.com/transmission/transmission), [TorrServer](https://github.com/YouROK/TorrServer)||✅||lsd (udp)|BitTorrent local peer discovery|
|**7700**|[Meilisearch](https://github.com/meilisearch/meilisearch)|✅|||http|Used by librechat and karakeep|
|**7881**|[LiveKit](https://github.com/livekit/livekit)||✅||ice (tcp)|WebRTC media over TCP, to forward for calls from outside the LAN|
|**7882**|[LiveKit](https://github.com/livekit/livekit)||✅||ice (udp)|WebRTC media (mux, instead of 50000-60000), to forward for calls from outside the LAN|
|**8097**|[Fail2Ban](https://github.com/fail2ban/fail2ban)|✅|||http|Feed-back if banned IP|
|**8098**|[Fail2Ban](https://github.com/fail2ban/fail2ban)|✅|||https|Feed-back if banned IP|
|**8107**|[Typesense](https://github.com/typesense/typesense)|✅|||http|Peering port|
|**8116**|[Portainer](https://github.com/portainer/portainer)|✅|||tcp|Edge agent tunnel|
|**8125**|[Netdata](https://github.com/netdata/netdata)|✅|||statsd (tcp, udp)|Netdata default, same port as gitea: to move|
|**8171**|[AnythingLLM](https://github.com/Mintplex-Labs/anything-llm)|✅|||http|Collector|
|**8190**|[authentik](https://github.com/goauthentik/authentik)|✅|||https||
|**8191**|[authentik](https://github.com/goauthentik/authentik)|✅|||http|Metrics|
|**8192**|[authentik](https://github.com/goauthentik/authentik)|✅|||http|Debug|
|**8193**|[authentik](https://github.com/goauthentik/authentik)|✅|||http|Debug|
|**8194**|[ClickHouse](https://github.com/ClickHouse/ClickHouse)|✅|||http|Used by langfuse, plausible and oneuptime|
|**8195**|[ClickHouse](https://github.com/ClickHouse/ClickHouse)|✅|||clickhouse (tcp)|Native protocol|
|**8198**|[Langfuse](https://github.com/langfuse/langfuse)|✅|||http|Worker|
|**8200**|[ToolJet](https://github.com/ToolJet/ToolJet)|✅|||http|PostgREST|
|**8204**|[AliasVault](https://github.com/aliasvault/aliasvault)|✅|||smtp|SMTP service (25 patched), alias domains relayed by postfix|
|**8205**|[AliasVault](https://github.com/aliasvault/aliasvault)|✅|||smtp|SMTP service (587 patched)|
|**8218**|[Dify](https://github.com/langgenius/dify)|✅|||http|Code execution sandbox|
|**8223**|[ClickHouse](https://github.com/ClickHouse/ClickHouse)|✅|||http|Interserver (keeper config of oneuptime)|
|**8241**|[CryptPad](https://github.com/cryptpad/cryptpad)|✅|||http|Front worker|
|**8242**|[CryptPad](https://github.com/cryptpad/cryptpad)|✅|||http|Core worker|
|**8243**|[CryptPad](https://github.com/cryptpad/cryptpad)|✅|||http|Storage worker|
|**8244**|[CryptPad](https://github.com/cryptpad/cryptpad)|✅|||ws|Storage worker|
|**8248**|[Kong](https://github.com/Kong/kong)|✅|||http|Gateway (proxy) for the apps of the board|
|**8249**|[DomainMOD](https://github.com/domainmod/domainmod)|✅|||http|PHP built-in server, only during the reset (installer)|
|**8282**|[Invidious](https://github.com/iv-org/invidious)|✅|||http|invidious companion|
|**8796**|[qBittorrent](https://github.com/qbittorrent/qBittorrent)||✅||bittorrent (tcp, udp)|Seen bound to lo on the Pi5, to verify|
|**9100**|[Prometheus](https://github.com/prometheus/prometheus)||✅||http|prometheus-node-exporter (apt dependency)|
|**9181**|[ClickHouse](https://github.com/ClickHouse/ClickHouse)|✅|||keeper|Keeper of oneuptime|
|**9200**|[RAGFlow](https://github.com/infiniflow/ragflow)|✅|||http|Elasticsearch|
|**9234**|[ClickHouse](https://github.com/ClickHouse/ClickHouse)||✅||keeper raft|Keeper of oneuptime, binds all interfaces|
|**11332**|[Rspamd](https://github.com/rspamd/rspamd)|✅|||milter|Proxy worker (postfix)|
|**11333**|[Rspamd](https://github.com/rspamd/rspamd)|✅|||http|Normal worker|
|**19443**|[Portainer](https://github.com/portainer/portainer)|✅|||https||
|**21027**|[Syncthing](https://github.com/syncthing/syncthing)||✅||discovery (udp)|Local discovery|
|**22000**|[Syncthing](https://github.com/syncthing/syncthing)||✅||bep (tcp, udp)|Sync protocol|
|**27017**|[MongoDB](https://github.com/mongodb/mongo)|✅|||mongodb|Used by librechat, rocketchat, appsmith and timeful|
|**33060**|[MySQL](https://github.com/mysql/mysql-server)|✅|||mysqlx|X protocol|
|**42521**|[TorrServer](https://github.com/YouROK/TorrServer)||✅||bittorrent (tcp, udp)|Port seen on the Pi5, random by default|
|**45876**|[Beszel](https://github.com/henrygd/beszel)|✅|||ssh|beszel-agent|
|**51413**|[Transmission](https://github.com/transmission/transmission)||✅||bittorrent (tcp, udp)|Peer port|

### Outgoing ports

This is the list of outgoing ports on a device. The public ports `19XXn` of a cloud are not outgoing ports of the device: they listen on server.maxi.cloud (frps) and reach the device through the frp connection on 7000.

|Port|App|Destination|Protocol|Comment|
|-|-|-|-|-|
|**53**|system||dns (tcp, udp)|System resolver|
|**123**|system||ntp (udp)||
|**443**|[_Core_](https://github.com/maxi-cloud-labs/free)|maxi.cloud|https|Setup (`/master/*.json`), certificate, AI proxy, image downloads|
|**466**|Postfix|server.maxi.cloud|smtp (STARTTLS, SASL)|`relayhost` of every outgoing mail|
|**7000**|[frp](https://github.com/fatedier/frp)|server.maxi.cloud|frp|frpc, scenario hardware only (stopped in scenario headless server): carries http, https, ssh, mail, smtp, imap and pop3|
|**any**|[WireGuard](https://github.com/WireGuard/wireguard-linux)|VPN provider|wireguard (udp)|VPN client of the settings page, port of the provider (often 51820)|
|**any**|BitTorrent apps||bittorrent (tcp, udp)|qBittorrent, Transmission, TorrServer|

# Used listening ports on maxi.cloud

maxi.cloud and www.maxi.cloud are 209.188.18.154. server.maxi.cloud is 209.188.18.155, as the A records of the clouds in scenario hardware (in scenario headless server, only `mail.*` stays on it).

|Port|Address|Exe|Protocol|Comment|
|-|-|-|-|-|
|**80**|209.188.18.154|apache2|http|Web site, `/master/*.json` (setup, frp authentication plugin of frps)|
|**443**|209.188.18.154|apache2|https|Web site, `/master/*.json`, AI proxy|
|**7500**|209.188.18.154|frps|http|Dashboard and Prometheus metrics (`webServer`)|
|**53**|0.0.0.0|bind9|dns|Zone maxi.cloud (table records)|
|**8123**|127.0.0.1|haproxy-maxi.socket|text|Rebuild of the HAProxy config, called by setup-create-cloud.json and delete.json|
|**25**|209.188.18.155|postfix|smtp|MX of the clouds, relays to 19XX1 (transport table)|
|**80**|209.188.18.155|frps|http|`vhostHTTPPort`, Host → cloud|
|**443**|209.188.18.155|frps|https|`vhostHTTPSPort`, SNI → cloud|
|**465**|209.188.18.155|haproxy|smtps|SNI (`smtp.<fqdn>`) → frps 19XX4|
|**466**|209.188.18.155|postfix|smtp|Relay of the outgoing mails of the clouds (SASL)|
|**993**|209.188.18.155|haproxy|imaps|SNI (`imap.<fqdn>`) → frps 19XX3|
|**995**|29.188.18.155|haproxy|pop3s|SNI (`pop3.<fqdn>`) → frps 19XX5|
|**7000**|209.188.18.155|frps|frp|`bindPort`, connections of the frpc of the devices|
|**19XX1**|209.188.18.155|frps|smtp|Port 25 of the cloud, used by postfix only (scenario hardware)|
|**19XX2**|209.188.18.155|frps|ssh|Port 22 of the cloud, public|
|**19XX3**|209.188.18.155|frps|imaps|Port 993 of the cloud, behind haproxy|
|**19XX4**|209.188.18.155|frps|smtps|Port 465 of the cloud, behind haproxy|
|**19XX5**|209.188.18.155|frps|pop3s|Port 995 of the cloud, behind haproxy|

`19XXn` = 19000 + cloud ID × 10 + n, given by setup-create-cloud.json (`remotePort` of the frp protocols).

# Used listening ports on a cloudip server (scenario headless server)

|Port|Address|Exe|Protocol|Comment|
|-|-|-|-|-|
|**80**|0.0.0.0|haproxy|http|Host → cloud VM, PROXY v2|
|**443**|0.0.0.0|haproxy|https|SNI → cloud VM, PROXY v2|
|**465**|0.0.0.0|haproxy|smtps|SNI → cloud VM|
|**993**|0.0.0.0|haproxy|imaps|SNI → cloud VM|
|**995**|0.0.0.0|haproxy|pop3s|SNI → cloud VM|
|**8443**|0.0.0.0|socat (fc-listener)|mTLS|Setup and delete of clouds, from server.maxi.cloud (and 127.0.0.1) only|
|**10022**|127.0.0.1|socat (fc-wake)|tcp|Backup servers of HAProxy: wake a suspended cloud VM and relay the first connection|
|**10025**|127.0.0.1|socat (fc-wake)|tcp|Backup servers of HAProxy: wake a suspended cloud VM and relay the first connection|
|**10080**|127.0.0.1|socat (fc-wake)|tcp|Backup servers of HAProxy: wake a suspended cloud VM and relay the first connection|
|**10443**|127.0.0.1|socat (fc-wake)|tcp|Backup servers of HAProxy: wake a suspended cloud VM and relay the first connection|
|**10465**|127.0.0.1|socat (fc-wake)|tcp|Backup servers of HAProxy: wake a suspended cloud VM and relay the first connection|
|**10993**|127.0.0.1|socat (fc-wake)|tcp|Backup servers of HAProxy: wake a suspended cloud VM and relay the first connection|
|**10995**|127.0.0.1|socat (fc-wake)|tcp|Backup servers of HAProxy: wake a suspended cloud VM and relay the first connection|
|**19XX1**|0.0.0.0|haproxy|smtp|Port 25 of the cloud VM, from server.maxi.cloud only|
|**19XX2**|0.0.0.0|haproxy|ssh|Port 22 of the cloud VM|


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

Addresses of a cloud, in both scenarios: `10.<cloud ID / 256>.<cloud ID % 256>.x`, `.1` for the cloud itself (the hardware in scenario hardware, the cloud VM in scenario headless server) and `.<containerID>` (2 to 254) for the VMs of its apps. Each VM has a tap `fc<cloud ID>-<x>` on the host, which is also its gateway (169.254.0.1). In scenario headless server, the nft table `inet maxi` of the cloudip server only lets a VM talk to its own cloud and to the Internet.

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

Any app with a web interface is hosted by Apache2 (potentially with some reverse proxy). For each app, an alias /_app_/ redirects to the _core_ web app, located at /usr/local/modules/_core_/web. Another alias /_app_/auth redirects internally to http://localhost:8091/auth which is handled by the Better Auth backend. Read also the apps [permissions](permissions) page for more information about the access restriction of each app web interface.
