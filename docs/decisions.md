# decisions

the design decisions that shaped the setup are in the [readme](../README.md#design-decisions). this file keeps what was considered and rejected, and what is still open. the history is the git log.

## considered and rejected
- **off-site copy of the backups:** accepted risk. a weekly copy on the main pc covers a dead server disk, not theft or fire.
- **public adguard dns** instead of a self-hosted adguard home.
- **dns over ipv6:** dns stays ipv4 only.
- **quad9 as the only upstream:** cloudflare doh stays as a second upstream so dns keeps working if quad9 is down.
- **`latest` tags or renovate automerge:** every update stays a reviewed pr.
- **a vm per service, port forwarding on the router.**
- **csp hashes for inline scripts:** the scripts moved to `.js` files instead, so the csp stays strict without hashes.
- **a self-hosted ai agent (hermes):** ran from 2026-11-20 to 2026-12-23. i hardly chatted with it, it only answered while the main pc was on, a 12b model is weak at agent tasks, and it could run commands on the lan. its one daily job, the status report, never needed a model and is a systemd timer now.
- **an agent that can change the servers:** changes go through reviewed prs only.
- **internal https for lan services through caddy:** lan only, and no service needs it; certificate upkeep for nothing.
- **`pct snapshot` for the docker lxc:** proxmox can't snapshot a ct with a host bind mount; a fresh `vzdump` before risky changes instead.
- **guest access on the smb share** to please windows 11.
- **rocm in lm studio, thinking mode for the agent:** both slower for little gain; benchmark and details in [hermes/README.md](../hermes/README.md).
- **an explicit `dependencyDashboard` in `renovate.json`:** already on through `config:recommended`.
- **automatic off-site copy of the bitwarden exports:** the cloud vault is already off-site; the exports cover losing it, and losing the house at the same time is unlikely. not worth a sync tool and another stored login on the pc. a copy dragged to cloud storage by hand now and then is enough (the files are encrypted).
- **vaultwarden, as a replacement or a backup of bitwarden:** a second server doesn't sync with the cloud vault and would sit on a box without an off-site copy. a weekly encrypted export covers the backup instead (see the readme).
- **spotdl synced from spotify (liked songs or playlists):** needs the spotify web api with user login since february 2026, so a premium developer app; i don't have premium. a rolling liked-songs window is impossible without it.
- **radarr and sonarr web uis, nzb360 or cupola on the phone** instead of seerr: sonarr can only search, not browse; nzb360 charges for remote management; cupola needs seerr for browsing anyway.
- **tailscale funnel for the website:** worked, but only on a `.ts.net` name. replaced by a cloudflare tunnel when the site got its own domain.

## open
- [ ] remote access to jellyfin from the phone without tailscale on it (likely the cloudflare tunnel).
- [ ] a second copy of the immich photos on another machine. until then immich is an extra copy, never the only one.
- [ ] more storage (bigger hdd or ssd): considered, not decided.
