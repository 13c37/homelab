# homelab

my home server: a repurposed office desktop running proxmox. it does dns filtering, media streaming, a private photo cloud, monitoring, a file share, a public website and a discord bot, with no port open on the router.

## hardware

- **server:** 2-core intel cpu with an integrated gpu (quick sync), 16 gb ram, an ssd for the system and an hdd for media and backups.
- **llm inference:** lm studio on my main pc (16 gb gpu). the server has no gpu worth using for that.

## architecture

```mermaid
flowchart LR
  internet((internet)) -->|https| cf[cloudflare<br>13c37.dev]
  phone[phone / laptop<br>on tailscale] --> ts[tailscale]
  lan[lan clients] -->|dns :53| adg
  lan -->|smb| smb

  tgapp[telegram<br>on phone] <--> tg[(telegram)]

  subgraph pve[proxmox ve]
    ts
    report[daily report<br>systemd timer]
    subgraph ct[docker lxc · unprivileged]
      adg[adguard home]
      jf[jellyfin<br>igpu transcoding]
      imm[immich<br>photo cloud]
      kuma[uptime kuma]
      bes[beszel]
      hp[homepage]
      media[media stack<br>library management for jellyfin]
      mdl[musicdl]
      smb[samba share 'media']
      lain[lain<br>discord music bot]
      subgraph site[site stack]
        cfd[cloudflared] --> caddy[caddy]
      end
    end
  end

  cf <-->|outbound tunnel| cfd
  adg -->|dns-over-https| doh[(quad9 / cloudflare)]
  hdd[(hdd)] --- jf
  hdd --- imm
  hdd --- smb
  hdd --- media
  hdd --- mdl
  hdd --- lain
  report -->|https| tg
  hermes[hermes lxc<br>ai agent] -->|lan| lms[lm studio<br>on main pc]
  hermes -->|https| tg
```

## services

| service | purpose | access |
|---|---|---|
| [adguard home](stacks/adguard) | network-wide ad, tracker and malware blocking; upstreams quad9 and cloudflare over dns-over-https | lan dns (`:53`), web ui lan only |
| [jellyfin](stacks/jellyfin) | media server with quick sync hardware transcoding | lan + tailscale |
| [immich](stacks/immich) | private photo cloud with phone upload; the photos are not in the proxmox backup, only [copied to the main pc](backup/pull.ps1) every week | `:2283`, lan + tailscale |
| [uptime kuma](stacks/uptime-kuma) | uptime monitoring of the main services, including the public site | `:3001`, lan + tailscale |
| [beszel](stacks/beszel) | history of cpu, ram, disk and network, per container too; shows why something is slow or down | `:8090`, lan + tailscale |
| [homepage](stacks/homepage) | dashboard with links and live status | `:3010`, lan |
| [site](stacks/site) | static website served by caddy, public on [13c37.dev](https://13c37.dev) through a cloudflare tunnel | internet (https) |
| [musicdl](stacks/musicdl) | downloads the songs on my lists (csv export, spotify account data or `artist - title` lines on the share) from youtube music into the jellyfin library, one playlist per list | no host ports, outbound only |
| [media](stacks/media) | library management for jellyfin, also usable from the phone; shares openly licensed research papers through the vpn | lan + tailscale |
| [lain](stacks/lain) | discord music bot (patched lavamusic + lavalink), plain-text replies and an llm chat (a cloud api, no local model) with private web search (searxng) and charts (quickchart), plus an attachment archive on the hdd (`/media/lain-archive`, 20 gb cap per server); the bot's code is in a private repo | discord only, no host ports |
| [samba](samba/smb.conf) | `media` share for windows, dedicated user, no guest access | lan |
| [daily report](status/homelab-report.sh) | every evening: problems first, then disks, backups and pending updates, the rest folded | telegram message, outbound only |
| backups | daily (evening) proxmox backup of both lxcs to the hdd; the newest of each is [copied to the main pc](backup/pull.ps1) every week, with the immich photos and the picture folders | |
| [bitwarden export](bitwarden/export.ps1) | weekly password-protected export of my bitwarden vault, on the main pc and on the hdd | |

## layout

```
.github/workflows/      ci: secret scan, compose validation, shellcheck
backup/pull.ps1         weekly copy of the newest backups, the immich photos and the picture folders to the main pc (runs there)
bitwarden/export.ps1    weekly bitwarden vault export (runs on the main pc)
deploy/                 gitops: deploy script + systemd timers (merge to main = deploy), site and bot sync
docker/daemon.json      docker daemon settings inside the lxc (log rotation, live-restore)
docs/decisions.md       rejected ideas and open items
hermes/                 ai agent in its own lxc: setup notes
proxmox/docker-lxc.conf lxc definition (unprivileged, nesting, igpu passthrough, hdd bind mount)
samba/smb.conf          file share config (reference copy, applied by hand)
stacks/<service>/       one docker compose stack per service
status/                 daily report and its read-only status scripts
```

runtime data (`config/`, `data/`, …), `.env` files and the website content are not in this repo.

## design decisions

- **one unprivileged lxc with docker** instead of a vm per service: far less ram overhead on a 2-core cpu. `nesting=1` and `keyctl=1` make docker work inside the container.
- **igpu passthrough into the lxc** (`dev0: /dev/dri/renderD128`) plus `group_add: 992` in the jellyfin stack, so transcoding runs on quick sync instead of maxing out the cpu.
- **host networking** only for adguard (dns on port 53 for the whole lan) and jellyfin (client auto-discovery); everything else uses port mappings.
- **public website without port forwarding:** a cloudflared container connects out to cloudflare, which terminates https for 13c37.dev and passes requests to caddy. the home ip stays hidden and it works behind cgnat. the trade-off: cloudflare sees the traffic, fine for a public static page. it replaced tailscale funnel, which can't use an own domain.
- **pinned image versions, updated through renovate prs** instead of `latest`: every update is reviewed with its changelog and can be rolled back by reverting one commit. exception: apps that migrate their data on start, like jellyfin, [can't go back](https://jellyfin.org/docs/general/administration/backup-and-restore/) to an older version without a backup from before the update.
- **bounded docker logs** ([docker/daemon.json](docker/daemon.json)): the default log driver grows without limit and would eventually fill the 38 gb container disk. `local` driver, 3 × 10 mb per container.
- **`live-restore`** in the same file: a docker patch update restarts only the daemon, not the containers, so dns and the site stay up. docker [supports this for patch releases only](https://docs.docker.com/engine/daemon/live-restore/), without skipping any; for bigger updates, plan a restart of every container.
- **automatic os updates in the docker lxc** (`unattended-upgrades` with debian's default origins: security and stable point releases). docker itself and the proxmox host are updated by hand once a month, because those updates can restart every container or need a reboot.
- **media is read-only for jellyfin**, and it only sees its library folders, not the backups and archives on the same share; writes come from the samba share, the download stacks (media, musicdl) and lain's archive.
- **outside heartbeat:** uptime kuma and the daily report run on the server itself, so they go silent together with it. a timer in the docker lxc ([deploy/heartbeat.timer](deploy/heartbeat.timer)) pings an external check (healthchecks.io) every 5 minutes; when the pings stop (power, router, internet or the lxc down), the check alerts me. outbound only, no server of my own outside the house. the ping url lives only on the server (`/etc/homelab-heartbeat.env`).
- **bitwarden stays in the cloud, backed up by an export** instead of self-hosting vaultwarden: a second server would not sync with the cloud vault, and it would live on a box without an off-site copy. a scheduled task on the main pc ([bitwarden/export.ps1](bitwarden/export.ps1)) exports the vault weekly as password-protected `encrypted_json` (restorable without the bitwarden account), keeps 12 on the pc and copies them to the hdd through the samba share. the api key, master password and export password are stored dpapi-encrypted for my windows user only. the daily report warns when the newest export on the hdd is older than 8 days.
- **own music library instead of spotify:** since february 2026 the spotify api reads playlists and liked songs only with your own developer app, which needs premium. so nothing reads from spotify: a small container ([stacks/musicdl](stacks/musicdl)) takes lists i drop on the share, finds each song on youtube music (yt-dlp, ytmusicapi), saves it as opus and writes an `.m3u8` per list for jellyfin. first 500 songs per list; songs that leave a list stay on disk, trimming is by hand.
- **daily report as a plain timer, not an agent job:** a script on the proxmox host reads both sides itself and posts to telegram, so it needs no ssh keys, no llm and no second lxc.

## problems i ran into

**dns loop in the lxc.** docker could not pull images (`lookup registry-1.docker.io: i/o timeout`). the lxc inherited the host's resolver, which after installing tailscale on the host was magicdns (`100.100.100.100`), reachable only on the host itself.
fix: pinned the lxc's dns to quad9 with `pct set <id> --nameserver …` and restarted docker. the server no longer depends on its own adguard to resolve names.

**windows 11 refused the smb share** ("organization's security policies block unauthenticated guest access"). windows 11 blocks guest smb logons, and a wrong username was silently mapped to guest (`map to guest = Bad User`).
fix: a real samba password for the share user, `map to guest = never`, credentials in windows credential manager. no windows security setting was weakened.

**website unreachable after renaming the node** (when the site still ran through tailscale funnel). caddy used `network_mode: service:site-ts`, so recreating only the tailscale container left caddy attached to the old network namespace.
fix: always recreate containers that share a network namespace together. the cloudflare setup uses a normal docker network instead.

## deployment (gitops)

the server runs a checkout of this repo at `/opt/homelab`. a systemd timer ([deploy/](deploy)) fetches `main` every 5 minutes and redeploys only the stacks whose files changed:

```
renovate pr → ci → review & merge → server pulls → docker compose up -d
```

- nothing merges automatically, so review stays the gate: merging is deploying.
- `git merge --ff-only`: if a file was edited by hand on the server, the deploy stops instead of overwriting it.
- a failed stack is retried on the next run, the others aren't deployed again. a changed config file recreates only the service that mounts it (new mounts: add them in `deploy.sh`). deploy and `lain-sync` share a lock, so they never run compose at the same time. logs: `journalctl -u homelab-deploy`.
- polling instead of a webhook, because the server accepts no inbound connections.

**website content** lives in a private repo, so this one stays config only. a second timer (`site-sync`, every minute) pulls it with a read-only deploy key and copies an allowlist of web files (html, css, js, images, videos, fonts) from the commit into `stacks/site/www/`. files are replaced one by one (temp file, then rename), so caddy's bind mount keeps working and the site never restarts. a commit without `index.html` is refused, and a broken sync never holds back stack deploys. logs: `journalctl -u site-sync`.

**bot code** (lain, a patched lavamusic) is private too, because the upstream license forbids publishing modified versions. a third timer (`lain-sync`, every 5 minutes) pulls it to `/opt/lain` with a read-only deploy key and rebuilds the bot when it changed; the stack itself stays here. logs: `journalctl -u lain-sync`.

**secrets** (tunnel token, bot tokens, allowed hosts) live in each stack's `.env` on the server; `.env.example` shows the shape. new stack: `cp .env.example .env`, fill it in, `chmod 600 .env`, `docker compose up -d`.

**updates:** renovate checks weekly and opens a pr per update; patch updates of the non-critical images are grouped (adguard, jellyfin, cloudflared and caddy stay single prs and are merged by hand; immich gets its own pr, its postgres is only updated by hand).

## restore

backups are proxmox `vzdump` archives. on the proxmox host:

```bash
pvesm list <backup-storage> --content backup          # find the archive
pct restore <new-id> <backup-storage>:backup/vzdump-lxc-<id>-<date>.tar.zst --storage local-lvm
pct start <new-id>
```

**testing a backup** also goes under a new id, but the copy brings its original's ip, mounts, tokens and timers along. started as it is, it would fight the running container for its address, start a second bot and tunnel, and write to the same media folder. so it gets no network and no media before its first start:

```bash
pct restore <new-id> <backup-storage>:backup/vzdump-lxc-<id>-<date>.tar.zst --storage <storage>
pct config <new-id>                                   # net0 = network, mp0 = media bind mount (docker lxc only)
pct set <new-id> --onboot 0 --delete net0,mp0         # without mp0 for a container that has none
pct start <new-id>
pct exec <new-id> -- ls /opt /root                    # look around: files there, services start
pct stop <new-id> && pct destroy <new-id>
```

`<storage>` needs room for the container's full contents and has to allow containers (`pvesm status --content rootdir`; for a directory storage that only holds backups, `pvesm set <storage> --content backup,rootdir`). not the ssd pool if the copy doesn't clearly fit: the running containers write to the same pool, and they break when it's full. i repeat this every few months.

**second copy:** the backups share the hdd with the media, so a task on the main pc ([backup/pull.ps1](backup/pull.ps1)) pulls the newest archive of each lxc and the newest host config every sunday, compares checksums and keeps two of each. it also adds new immich originals, database dumps and the picture folders of the share (videos in them too); a file deleted on the server stays in the copy. it pulls over ssh, so the server has no access to the pc. the daily report warns when the last good copy is older than 8 days. to restore from it, copy the archive back into the backup storage's `dump` folder first.

**accepted risk:** no off-site copy, and the media (except the immich photos and the picture folders) has no second copy. new photos and pictures wait up to a week for theirs. pictures deleted on the main pc stay on the share (its hourly copy there never deletes) and in the weekly copy. theft or fire loses server and pc together.

## roadmap

open items are in [docs/decisions.md](docs/decisions.md#open).
