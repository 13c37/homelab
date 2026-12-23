# media stack

seerr is the page to browse and request titles, prowlarr knows the indexers, radarr (movies) and sonarr (tv) search and sort, qbittorrent downloads through a vpn container, [jellyfin](../jellyfin) plays the result. it replaces the same apps on the main pc, so that one can be off.

## what has to exist before the first deploy?

merging deploys, and without these steps `gluetun` never gets healthy and the deploy fails:

1. proxmox host: pass the tunnel device into the docker lxc, then restart it (dns is down for about a minute):
   `pct set <id> --dev1 /dev/net/tun && pct reboot <id>`
2. docker lxc: folders, owned by the media user:
   `mkdir -p /media/video/torrents /media/video/movies /media/video/tv && chown -R 1000:1000 /media/video`
3. docker lxc: `.env` in this folder from `.env.example`, `chmod 600 .env`.
4. docker lxc: `install -d -o 1000 -g 1000 config/seerr` in this folder. seerr doesn't run as root and can't write to a folder docker created.

## how do the apps connect?

| in | setting | value |
|---|---|---|
| qbittorrent | first login | user `admin`, password from `docker logs qbittorrent`; set your own right away |
| qbittorrent | default save path | `/data/torrents` |
| radarr / sonarr | download client | host `gluetun`, port `8080` (qbittorrent has no name of its own, it shares gluetun's network) |
| radarr / sonarr | root folder | `/data/movies` / `/data/tv` |
| prowlarr | apps | `http://radarr:7878`, `http://sonarr:8989`, prowlarr itself is `http://prowlarr:9696` |
| jellyfin | libraries | `/media/video/movies`, `/media/video/tv` |
| seerr | first login | jellyfin, `http://<server-ip>:8096` (jellyfin is on the host network, so it has no name here), with a jellyfin admin account |
| seerr | radarr / sonarr | host `radarr`, port `7878` / host `sonarr`, port `8989`; tick default server, enable scan and automatic search |

## how do i add a title from the phone?

1. away from home: turn tailscale on. it routes the home lan, so the address stays the same. android runs one vpn at a time, so another vpn app (e.g. an ad blocker) is off meanwhile. on the home wifi tailscale isn't needed.
2. open `http://<server-ip>:5055`, in chrome "add to home screen" makes it an icon.
3. pick a title and request it. the server does the rest, the phone can go offline.

seerr is never published to the internet: it holds the api keys of radarr and sonarr.

## how do i check the vpn?

`docker exec qbittorrent curl -s https://ipinfo.io/ip` must not print the home ip. after `docker stop gluetun` the same command must fail.

## why one mount for downloads and library?

hardlinks only work inside one mount. with separate mounts every import is a full copy: twice the space and slow on one hdd. radarr and sonarr see only `/media/video`, not the rest of the share.
