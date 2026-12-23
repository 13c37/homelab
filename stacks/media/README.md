# media stack

prowlarr knows the indexers, radarr (movies) and sonarr (tv) search and sort, qbittorrent downloads through a vpn container, [jellyfin](../jellyfin) plays the result. it replaces the same apps on the main pc, so that one can be off.

## what has to exist before the first deploy?

merging deploys, and without these steps `gluetun` never gets healthy and the deploy fails:

1. proxmox host: pass the tunnel device into the docker lxc, then restart it (dns is down for about a minute):
   `pct set <id> --dev1 /dev/net/tun && pct reboot <id>`
2. docker lxc: folders, owned by the media user:
   `mkdir -p /media/video/torrents /media/video/movies /media/video/tv && chown -R 1000:1000 /media/video`
3. docker lxc: `.env` in this folder from `.env.example`, `chmod 600 .env`.

## how do the apps connect?

| in | setting | value |
|---|---|---|
| qbittorrent | first login | user `admin`, password from `docker logs qbittorrent`; set your own right away |
| qbittorrent | default save path | `/data/torrents` |
| radarr / sonarr | download client | host `gluetun`, port `8080` (qbittorrent has no name of its own, it shares gluetun's network) |
| radarr / sonarr | root folder | `/data/movies` / `/data/tv` |
| prowlarr | apps | `http://radarr:7878`, `http://sonarr:8989`, prowlarr itself is `http://prowlarr:9696` |
| jellyfin | libraries | `/media/video/movies`, `/media/video/tv` |

## how do i check the vpn?

`docker exec qbittorrent curl -s https://ipinfo.io/ip` must not print the home ip. after `docker stop gluetun` the same command must fail.

## why one mount for downloads and library?

hardlinks only work inside one mount. with separate mounts every import is a full copy: twice the space and slow on one hdd. radarr and sonarr see only `/media/video`, not the rest of the share.
