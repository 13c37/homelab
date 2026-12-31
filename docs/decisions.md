# decisions

the design decisions that shaped the setup are in the [readme](../README.md#design-decisions). this file keeps what was considered and rejected, and what is still open. the history is the git log.

## principles

what the decisions have in common, as a guide for new ones. a specific decision wins over a principle; a case no principle covers goes to the maintainer.

1. **every change goes through a reviewed pr.** what runs on the server is what git says, with versions pinned. (proof: rejected: `latest` tags and renovate automerge; rejected: an agent that can change the servers)
2. **open no door into the home network.** outside access goes through an outbound tunnel or a private network. (proof: rejected: port forwarding on the router; the site moved to a cloudflare tunnel, #74)
3. **a service has to earn its upkeep.** if it adds maintenance or risk for little use, it goes or never comes. (proof: the self-hosted agent was removed and the status report became a systemd timer, #100, and it only came back once a better model fixed its weak tool use; rejected: internal https for lan services; rejected: vaultwarden)
4. **back up as far as the loss is worth, and write down the rest.** a simple copy covers the likely failure, and the remaining risk is named. (proof: weekly copy on the main pc, #95 and #101; rejected: off-site backups and automatic off-site bitwarden exports, #59)

## considered and rejected
- **off-site copy of the backups:** accepted risk. a weekly copy on the main pc covers a dead server disk, not theft or fire.
- **public adguard dns** instead of a self-hosted adguard home.
- **dns over ipv6:** dns stays ipv4 only.
- **quad9 as the only upstream:** cloudflare doh stays as a second upstream so dns keeps working if quad9 is down.
- **`latest` tags or renovate automerge:** every update stays a reviewed pr.
- **a vm per service, port forwarding on the router.**
- **csp hashes for inline scripts:** the scripts moved to `.js` files instead, so the csp stays strict without hashes.
- **a self-hosted ai agent (hermes), first run:** 2026-11-20 to 2026-12-23. i hardly chatted with it, it only answered while the main pc was on, a 12b model is weak at agent tasks, and it could run commands on the lan. its one daily job, the status report, never needed a model and is a systemd timer now. back since 2026-12-31, see [why hermes is back](#why-hermes-is-back).
- **an agent that can change the servers:** changes go through reviewed prs only.
- **internal https for lan services through caddy:** lan only, and no service needs it; certificate upkeep for nothing.
- **`pct snapshot` for the docker lxc:** proxmox can't snapshot a ct with a host bind mount; a fresh `vzdump` before risky changes instead.
- **guest access on the smb share** to please windows 11.
- **rocm in lm studio:** slower for little gain; benchmark in [hermes/README.md](../hermes/README.md).
- **a local model as fallback for the discord bot:** ran until 2026-12-31. the pc now has one model for the agent, and lm studio answers a request for a missing model with whatever it has, so the bot would have talked through the wrong one. without its api the chat fails visibly instead.
- **an explicit `dependencyDashboard` in `renovate.json`:** already on through `config:recommended`.
- **automatic off-site copy of the bitwarden exports:** the cloud vault is already off-site; the exports cover losing it, and losing the house at the same time is unlikely. not worth a sync tool and another stored login on the pc. a copy dragged to cloud storage by hand now and then is enough (the files are encrypted).
- **vaultwarden, as a replacement or a backup of bitwarden:** a second server doesn't sync with the cloud vault and would sit on a box without an off-site copy. a weekly encrypted export covers the backup instead (see the readme).
- **spotdl synced from spotify (liked songs or playlists):** needs the spotify web api with user login since february 2026, so a premium developer app; i don't have premium. a rolling liked-songs window is impossible without it.
- **radarr and sonarr web uis, nzb360 or cupola on the phone** instead of seerr: sonarr can only search, not browse; nzb360 charges for remote management; cupola needs seerr for browsing anyway.
- **syncthing, freefilesync or immich for the picture folders of the main pc:** an hourly robocopy task that only adds and updates stays. a deletion on the pc must not reach the server; syncthing would pass it on, freefilesync's update mode does what robocopy already does, and immich is for viewing: uploads go into its own library, not the folders on the share.
- **tailscale funnel for the website:** worked, but only on a `.ts.net` name. replaced by a cloudflare tunnel when the site got its own domain.

- **sharing more than the open papers with the swarm helper** (its "all collections" or anna's archive parts): those are mostly books, comics and software without a licence to pass them on. only the cc by and cc0 paper bundles run, see the [media readme](../stacks/media/README.md#what-does-papers-share).

## why hermes is back
- **hermes, the self-hosted agent, runs again since 2026-12-31**, planned as a two-week trial and kept the same day after the tests passed. a better model fits the pc now (`ternary-bonsai-2.5-27b-mtp`), which fixes one of the reasons it was retired: the weak tool use. the others still hold: it only answers while the pc is on, and it can run commands in its lxc. since the same day the proxmox firewall keeps it off the lan ([what it may reach](../hermes/README.md#design-decisions)). it gets no rights on the servers, and the status report stays a systemd timer.

## open
- [ ] remote access to jellyfin from the phone without tailscale on it (likely the cloudflare tunnel).
- [ ] more storage (bigger hdd or ssd): considered, not decided.
