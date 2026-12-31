# media stack

seerr is the page to browse and request titles, prowlarr knows the indexers, radarr (movies) and sonarr (tv) search and sort, qbittorrent downloads through a vpn container, [jellyfin](../jellyfin) plays the result. it replaces the same apps on the main pc, so that one can be off.

## what has to exist before the first deploy?

merging deploys, and without these steps `gluetun` never gets healthy and the deploy fails:

1. proxmox host: pass the tunnel device into the docker lxc, then restart it (dns is down for about a minute):
   `pct set <id> --dev1 /dev/net/tun && pct reboot <id>`
2. docker lxc: folders, owned by the media user:
   `mkdir -p /media/video/torrents /media/video/movies /media/video/tv && chown -R 1000:1000 /media/video`
3. docker lxc: `.env` in this folder from `.env.example`, `chmod 600 .env`.
4. docker lxc: `install -d -o 1000 -g 1000 -m 700 /media/papers`, the folder of the paper sharing.
5. docker lxc: `install -d -o 1000 -g 1000 config/seerr` in this folder. seerr doesn't run as root and can't write to a folder docker created.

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

## what does papers share?

openly licensed research papers, over bittorrent, with the [swarm helper](https://swarm.manyarchives.org/release/swarm/) of many copies. the same project also spreads anna's archive, so the container is limited to one small part of it:

| limit | how |
|---|---|
| only the 28 paper bundles "hosted by many copies" (27.4 gb, about 1 gb each) | `papers/bundles.txt` lists hash and name; `papers/start.py` refuses a share with anything else in it |
| open licence | on 2026-12-31 every paper in them (2926) was looked up in pubmed central's own metadata: 2756 cc by, 170 cc0, none retracted, and the file sizes match. a torrent can't change without a new hash |
| 20 gb on the hdd, 1 mib/s upload | `GB` and `UPLOAD_KIB` in `papers/start.py` |
| no reports to the project | the helper runs without `--sync` |
| only through the vpn | gluetun's network, like qbittorrent; `start.py` also asks cloudflare whether the request came through warp and stops if not |
| only its own folder | not root, read-only image, no capabilities, `/media/papers` is the one mount |

- the helper's code comes from the release that was read first, pinned by checksum. a new release fails the build until someone reads it and changes the checksum. the build is cached on the server; if the cache is pruned and the file is gone, deploys of this stack fail until the service is removed or the file is replaced, the running containers keep going.
- on its first start it asks the project's server once for a share (through the vpn) and keeps it in `/media/papers/share`. that folder holds a private token.
- warp opens no port for others, so peers can't connect from outside; it only uploads over connections it opened itself. it helps less than a client with an open port.
- check: `docker logs papers` shows the vpn address first, then how much is verified.
- stop for good: remove the service, then `docker rm -f papers` and delete `/media/papers`.

## why one mount for downloads and library?

hardlinks only work inside one mount. with separate mounts every import is a full copy: twice the space and slow on one hdd. radarr and sonarr see only `/media/video`, not the rest of the share.
