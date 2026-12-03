This page documents the ports that are used both in the image/device and on the server.

# Used ports in the image

This is the list of all used ports in the image, separated between listening ports and outgoing ports.

### Listening ports (127.0.0.1)
- mosquitto: 1883 (zigbee2mqtt)
- webssh2: 2222 (reverseproxy)
- immich: 2283 (reverseproxy), 3003
- invidious: 3000, 8282 (reverseproxy)
- betterauthstudio: 3002
- librechat: 3080 (reverseproxy)
- rocketchat: 3100 (reverseproxy)
- ente: 3200 (reverseproxy)
- lobechat: 3210 (reverseproxy)
- mysql: 3306, 33060
- litellm: 4001 (reverseproxy)
- openfang: 4200 (reverseproxy)
- signoz: 4317, 4318, 8113 (reverseproxy)
- openobserve: 5080 (reverseproxy)
- postgres: 5432
- n8n: 5678
- redis: 6379
- frp: 7400
- meilisearch: 7700
- whisparr: 6969 (reverseproxy)
- radarr: 7878 (reverseproxy)
- metube: 8089 (reverseproxy)
- triliumnotes: 8090 (reverseproxy)
- betterauth: 8091 (reverseproxy)
- _core_: 8094 (reverseproxy)
- zigbee2mqtt: 8095 (reverseproxy)
- jellyfin: 8096 (reverseproxy)
- tubesync: 8098 (reverseproxy)
- llamacpp: 8099 (reverseproxy)
- tabby: 8100 (reverseproxy)
- openwebui: 8101 (reverseproxy)
- pipedbackend: 8102 (reverseproxy)
- pipedproxy: 8103 (reverseproxy)
- shields: 8104 (reverseproxy)
- stirlingpdf: 8105 (reverseproxy)
- microbin: 8106 (reverseproxy)
- typesense: 8107, 8108 (reverseproxy)
- qbittorent: 8109 (reverseproxy)
- pihole: 8110 (reverseproxy)
- searxng: 8111 (reverseproxy)
- mastodon: 8112 (reverseproxy)
- signoz: 8113 (reverseproxy)
- portainer: 8115 (reverseproxy), 8116
- dillinger: 8117 (reverseproxy)
- newapi: 8118 (reverseproxy)
- rediscommander: 8119 (reverseproxy)
- fail2banui: 8120 (reverseproxy)
- silverbullet: 8121 (reverseproxy)
- syncthing: 8384 (reverseproxy)
- lidarr: 8686 (reverseproxy)
- portkey: 8787 (reverseproxy)
- sonarr: 8989 (reverseproxy)
- minio: 9000, 9001 (reverseproxy)
- transmission: 9091 (reverseproxy)
- prowlarr: 9696 (reverseproxy)
- wgdashboard: 10086
- rspamd: 11332, 11333, 11334
- stremio: 11470 (reverseproxy)
- promptfoo: 15500 (reverseproxy)
- openclaw: 18789 (reverseproxy)
- mongodb: 27017
- zeroclaw: 42617 (reverseproxy)

### Listening ports (0.0.0.0)
- ssh: 22
- postfix: 25 (mail), 465 (smtp)
- apache: 80 (http), 443 (https), 9400-9558 (modules)
- dovecot imaps: 110 (imaps), 143 (pop3s), 993 (imaps), 995 (pop3s)
- networkmanager: 546 (dhcpv6)
- avahi: 5353 (mdns)
- transmission: 6771, 51413, 60562
- qbittorent: 8796, 51037

### Listening ports (0.0.0.0 should be 127.0.0.1)
- homeassistant: 1900, 5353, 8123
- pinchflat: 4000 (reverseproxy)
- audiobookshelf: 8092 (reverseproxy)
- newapi: 8118 (reverseproxy)
- cockpit: 9090 (reverseproxy)
- ollama: 11434 (reverseproxy)

### Outgoing ports
- frp: 7000 (main), xxx22 (ssh), xxx25 (mail), xx465 (smtp), xx993 (imap), xx995 (pop3)
- postfix: 466


# Used listening ports on the Internet server

This is the list of all listening ports on the Internet server.

- frp: 80 (http), 443 (https), 7000 (client), 7500 (stats)
- haproxy: 465 (smtp), 993 (imap), 995 (pop3)
- postfix: 25 (email)
- bind9: 53 (dns)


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

### Internet -> cloud VM (scenario headless server)

The DNS records of the cloud point to the cloudip server, except `mail.*` (MX) which stays on server.maxi.cloud. HAProxy of the cloudip server plays the role of frps, and connects directly to the cloud VM.

Addresses of a cloud, in both scenarios: `10.<cloud ID / 256>.<cloud ID % 256>.x`, `.1` for the cloud itself (the hardware in scenario hardware, the cloud VM in scenario headless server) and `.<containerID>` (2 to 254) for the VMs of its modules. Each VM has a tap `fc<cloud ID>-<x>` on the host, which is also its gateway (169.254.0.1). In scenario headless server, the nft table `inet maxi` of the cloudip server only lets a VM talk to its own cloud and to the Internet.

- 19XX2: haproxy  -(cloudip)/(cloud VM)->  ssh (22)
- 25: postfix -(server)/(cloudip)-> haproxy (19XX1, server.maxi.cloud only) -> postfix (25)
- 80: haproxy (Host, PROXY v2)  -(cloudip)/(cloud VM)->  apache2 (80)
- 443: haproxy (SNI, PROXY v2)  -(cloudip)/(cloud VM)->  apache2 (443)
- 465: haproxy (SNI)  -(cloudip)/(cloud VM)->  postfix (465)
- 993: haproxy (SNI)  -(cloudip)/(cloud VM)->  dovecot (993)
- 995: haproxy (SNI)  -(cloudip)/(cloud VM)->  dovecot (995)

### cloud VM -> outside (scenario headless server)

- 465: postfix  -(cloud VM)/(server)->  postfix (466), as in scenario hardware


# Web sites

Any module with a web interface is hosted by Apache2 (potentially with some reverse proxy). For each module, an alias /_app_/ redirects to the _core_ web app, located at /usr/local/modules/_core_/web. Another alias /_app_/auth redirects internally to http://localhost:8091/auth which is handled by the Better Auth backend. Read also the modules [permissions](permissions) page for more information about the access restriction of each module web interface.
