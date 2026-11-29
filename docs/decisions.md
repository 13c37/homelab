# decisions

the design decisions that shaped the setup are in the [readme](../README.md#design-decisions). this file keeps what was considered and rejected, and what is still open. the history is the git log.

## considered and rejected
- **off-site copy of the backups:** accepted risk.
- **public adguard dns** instead of a self-hosted adguard home.
- **dns over ipv6:** dns stays ipv4 only.
- **quad9 as the only upstream:** cloudflare doh stays as a second upstream so dns keeps working if quad9 is down.
- **`latest` tags or renovate automerge:** every update stays a reviewed pr.
- **a vm per service, port forwarding on the router.**
- **csp hashes for inline scripts:** the scripts moved to `.js` files instead, so the csp stays strict without hashes.
- **an agent that can change the servers:** the local model only reads status, through forced-command ssh keys.
- **`pct snapshot` for the docker lxc:** proxmox can't snapshot a ct with a host bind mount; a fresh `vzdump` before risky changes instead.
- **guest access on the smb share** to please windows 11.
- **rocm in lm studio:** vulkan is faster and has no warm-up. thinking mode for the agent: slower for little gain on a 12b model.
- **an explicit `dependencyDashboard` in `renovate.json`:** already on through `config:recommended`.
- **other music bots instead of lavamusic:** red-discordbot + audio cog (a whole framework for one job), jmusicbot (unmaintained), muse (slash commands only), an own bot (needless effort). watchtower auto-updates for the bot.
- **lain stats as a play log with dashboards:** plain counters instead; no auto posts, scheduled recaps, dms, web dashboard, cross-server totals or backfill.

## open
- [ ] vaultwarden (password manager), reachable over tailscale only.
- [ ] internal https for lan services through caddy.
- [ ] own domain for the site, then maybe a cloudflare tunnel instead of the funnel.
- [ ] wake-on-lan from the agent so it can wake the main pc.
- [ ] decide whether the agent stays as is or gets replaced by another tool.
- [ ] more storage or a private photo cloud (bigger hdd, immich): considered, not decided.
- [ ] lain chat (built, off): allow the docker lxc on the lm studio port, set `LLM_URL` in the server `.env`, rebuild. watch for typos going to chat and the model being shared with the agent under load.
- [ ] lain chat later: a "think harder" mode, private web search, images, per-server toggle, token limit.
- [ ] lain stats maybe: a yearly "wrapped" command, opt-out.
- [ ] unattended-upgrades in the agent lxc (os updates are by hand now).
- [ ] docker runs with `live-restore: false`, so a docker update restarts every container (about a minute without dns).
