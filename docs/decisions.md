# decisions and history

the lasting design decisions with their reasons are in the readme ("design decisions", "problems i ran into"). this file keeps what was rejected, how things got here, and what is still open.

## rejected: do not re-propose
- off-site copy of the backups (accepted risk, decided 2026-11).
- public adguard dns instead of the own adguard home.
- adguard over ipv6; dns stays ipv4 only.
- changing the adguard blocklists.
- quad9 as the only upstream: cloudflare doh stays as a second upstream so dns keeps working if quad9 is down.
- `latest` image tags and unreviewed auto-updates (renovate automerge stays off).
- a vm per service; port forwarding on the router.
- csp hashes for inline scripts (scripts were moved to `.js` files instead).
- the local model making changes on the servers (read-only by construction).
- the proxmox web console for daily work (no ctrl+c/v); ssh from windows terminal instead.
- `pct snapshot` for ct 100 (unsupported with the bind mount); vzdump instead.
- weakening windows smb security to allow guest access.
- rocm runtime in lm studio (vulkan is faster, no warm-up); thinking mode for the agent.
- an explicit `dependencyDashboard` in `renovate.json` (already on via `config:recommended`, triggered a migration notice).
- other music bots instead of lavamusic: red-discordbot + audio cog (a full framework for one job), jmusicbot (unmaintained), muse (slash commands only), an own bot (needless effort). watchtower auto-updates for the bot.
- lain stats: plain counters instead of a play log; auto posts, scheduled recaps, dms, a web dashboard, cross-server totals, backfill.

## history
- 2026-11-17: proxmox installed on the spare pc (windows wiped, dedicated gpu removed, igpu for transcoding), no-subscription repos, ct 100 with docker, jellyfin first.
- 2026-11 (week 3): adguard home (self-hosted instead of public adguard dns), tailscale on the host, nightly backups, ct 100 dns pinned to quad9 (magicdns loop fix), samba fix for windows 11 (no guest).
- 2026-11-19: repo created (public, github account 13c37), initial config.
- 2026-11-21: hermes agent in ct 101 with lm studio on the gaming pc; lm studio port firewalled to ct 101; dhcp reservations for ct 101 and the pc; ct 101 added to the backup job; all images pinned, renovate (interactive mode, free plan) added; vulkan vs rocm benchmark.
- 2026-11-22: hermes readme fixed (system service, 64k context minimum, timezone, cron). report schedule moved 08:00 → 20:00, later 21:00 (current).
- 2026-11-23: log rotation, ci (gitleaks + compose validation), site security headers, restore docs; auto-deploy on merge (gitops timer) with server-only `.env`; read-only status scripts with explorer-style drive lines; unattended-upgrades in ct 100; adguard v1; csp broke the site's inline scripts → hashes → scripts moved to `.js` files. site node renamed to its own name; the site keeps its link to the github profile; a css comment hinting at another identity was removed.
- 2026-11-25: operating rules added (first as an agent notes file, renamed to `CONTRIBUTING.md` on 2026-11-29), ct 100 snapshot limitation documented, low-risk pushes allowed without asking, adguard dns healthcheck, lowercase-only writing style. host, ct 100 and ct 101 fully updated.
- 2026-11-26: discord music bot stack added as "tanya": pinned lavamusic build, youtube oauth, yt-cipher sidecar, pinned youtube-source snapshot. renamed to "lain" with a text-only quiet patch; `tanya` kept as a second prefix; lavalink and bun pinned exactly.
- 2026-11-27: repeat/back/last/again, typo hints, youtube fallback offers, delete replies with the command, stats (play log, design: 30 s counts as played, everyone sees everyone's stats, rolling week/month/year, busiest hour in europe/berlin), llm chat built but off by default, help reworked; 247 dropped.
- 2026-11-28: 247 back, mention says lain, `current` alias, plain replies, reacts instead of talking. one-off cleanup of extra ct 100 backups ran.
- 2026-11-29: docs split into `CONTRIBUTING.md` (rules), `docs/state.md` (state) and this file; the old lain design notes and plan under `docs/` were folded in here and removed. rule change: low-risk changes go through a pr and are merged without asking (before: pushed to `main` directly). git history rewritten once (old rules file renamed to `CONTRIBUTING.md` in every commit, tool mentions dropped from files, `.gitignore` and two commit messages), force-pushed with the "protect main" ruleset paused for the push; server checkout reset once. old commits stay reachable on github through the pull request refs and pages (#2–#31); only github support can purge those.
- 2026-11-29: site content versioned in a private repo (step 1, manual sync).
- 2026-11-29: site content auto-sync (step 2): ct 100 pulls the private repo every 5 min with a read-only deploy key and copies only the web files into `www/` in place (`deploy/site-sync.sh`), separate from `homelab-deploy`.
- 2026-11-29: lain stays quiet while a song loops: no new "playing:" line per round, the first one stays.
- 2026-11-29: ci for lain: build of the builder image, typecheck and tests on every change to `stacks/lain/lavamusic/`.

## open
- [ ] vaultwarden (password manager), reachable over tailscale only.
- [ ] internal https for lan services through caddy.
- [ ] own domain for the site, then maybe a cloudflare tunnel instead of the funnel (domain picked, see local notes).
- [ ] wake-on-lan from the agent so it can wake the gaming pc.
- [ ] decide whether the agent setup gets replaced by another ai tool (idea from 2026-11) or stays as is.
- [ ] more storage / private photo cloud (bigger hdd, immich): considered, not decided.
- [ ] lain chat, to enable: typecheck in the builder image → windows firewall: allow ct 100 on the lm studio port (needs ok) → `LLM_URL=http://<pc-lan-ip>:1234/v1` (+ optional `LLM_MODEL`) in the server `.env` → merge, rebuild, `docker compose up -d`. watch: `lain <typo>` goes to chat; shared model with the agent under load.
- [ ] lain chat later: "think harder" mode, private web search, images, per-server toggle, token limit; model comparison and discord policy check (research was stopped early).
- [ ] lain stats maybe: a yearly "wrapped" command, opt-out.
- [ ] ct 101 has no unattended-upgrades; os updates by hand.
- [ ] docker in ct 100 has `live-restore: false`, so docker updates restart every container.
- [x] the site content (`stacks/site/www/`) is only on the server and in its backups; no versioned copy.