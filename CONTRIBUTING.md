# homelab: contributing

this repo is the source of truth for my proxmox homelab: architecture, design decisions and restore steps are in [README.md](README.md), the agent lxc in [hermes/README.md](hermes/README.md), the current state in [docs/state.md](docs/state.md), history, rejected ideas and open items in [docs/decisions.md](docs/decisions.md). environment-specific details (ips, hostnames, accounts, backup job, inventory) are in a local notes file (`*.local.md`, gitignored, never committed).

## git and prs

- work on a branch, open a pr, squash-merge it once ci is green (title = pr title), then delete the branch.
- lasting decisions go into this file or `docs/` in the same pr that makes them.

## writing style: lowercase only

everything written in this repo is lowercase: commit messages, pr titles and bodies, issue and review comments, readmes and other docs, headings, changelog entries.
- this includes names and acronyms: proxmox, docker, github, dns, lxc, ci, pr.
- keep the original case only where changing it would break something: code, identifiers (`homelab-deploy`), file names and paths, commands, env vars, urls, and anything inside `backticks` or code blocks.
- commits: conventional commits, lowercase subject, e.g. `fix(site): recreate caddy with the ts sidecar`.

## repo-specific rules

### working style
- give exact copy-paste commands and always say which shell they run in: `root@pve` (proxmox host), `root@docker` (ct 100), `root@hermes` (ct 101) or powershell on the windows pc. one block at a time, steps numbered.
- access is ssh from windows terminal (`ssh pve`, `ssh docker`, `ssh hermes`), not the proxmox web console.
- storage numbers are shown like windows explorer: "x gb free of y gb" per drive, not percentages.
- before proposing an idea, check the rejected list in [docs/decisions.md](docs/decisions.md).

### safety on the servers
1. **read-only by default.** inspect freely (`pct list`, `pct config`, `docker ps`, logs, `df`, …). ask before every change on a server, however small.
2. **snapshot before changing a ct:** `pct snapshot <id> pre-<task>` (ct rootfs are on `local-lvm` = lvm-thin).
   - **ct 100 cannot be snapshotted** (proxmox doesn't support snapshots with the host bind mount `mp0`). take a fresh backup instead: `vzdump 100 --storage hdd-backups --mode snapshot --compress zstd` (no downtime, ~3.5 gb, ~2 min).
   - snapshots use the small ssd thin pool. delete them after the task (`pct delsnapshot <id> pre-<task>`), but only after i confirm.
   - if neither is possible, say so and give the latest backup: `pvesm list hdd-backups | grep lxc-<id>`.
3. **never without my explicit ok:** reboot/shutdown (host or ct), `pct stop`, deleting volumes/disks/backups/snapshots, `docker volume rm` / `docker system prune`, changes to firewall, network, bridges, dns, tailscale.
4. **ssh keys only.** never type, store, read out or forward passwords. don't print secrets (`.env`, `~/.hermes/.env`, `auth.json`, tailscale keys).
5. **the local model only reads.** the agent in ct 101 gets status through forced-command ssh keys; every change to the servers goes through a reviewed pr with my ok.

### tech
- one unprivileged docker lxc (ct 100) for all stacks, one stack per folder in `stacks/<service>/`. the agent has its own lxc (ct 101).
- every image is pinned to an exact version (or a commit sha for built images); updates only via renovate prs. no `latest`, no new dependencies without asking.
- runtime data (`config/`, `data/`, `conf/`, `work/`, `ts-state/`, `www/`) and `.env` live only on the server; `.env.example` shows the shape.
- **this repo is public:** never commit ips, lan hostnames, tailnet names, router model, account names, versions of host software, or secrets. those go in `.env` (server) or the local notes file.
- **lain (discord bot):** all code changes go into the upstream lavamusic checkout at the sha pinned in `stacks/lain/lavamusic/Dockerfile` and ship as `stacks/lain/lavamusic/lain.patch`; new code under `src/lain/`, every touched upstream line gets a `// lain:` comment. replies are plain text, lowercase, quiet, never ping (`allowedMentions: { parse: [] }`); reacts instead of talking where possible. recorder/stat writes are fire-and-forget and never block the player.

### design
- the site is static files only. no inline `<script>` or `onclick=""`: js goes in `.js` files, so the strict csp in `stacks/site/Caddyfile` stays without hashes.
- nothing on github may link my online identities beyond what the site itself shows (see the local notes file).
- docs explain the why (design decisions, problems fixed), so the readme also works as a portfolio piece.

### testing
- ci on every push/pr: gitleaks secret scan over the full history + `docker compose config -q` for every stack.
- lain: ci (`.github/workflows/lain.yml`, on changes under `stacks/lain/lavamusic/`) builds the builder image (patch applies on the pinned sha, bun build), then runs `node_modules/.bin/tsc --noEmit -p .` and `bun test` in it with dummy `TOKEN`/`CLIENT_ID`/`NODES` (the config schema needs them). same steps by hand on ct 100 if needed.
- after a deploy: `journalctl -u homelab-deploy` clean, `docker ps` healthy, the site answers over https, dns resolves.
- backups: test a restore under a new ct id every few months (see readme).

### deploy
- **stacks are gitops.** change files here → pr → merge to `main`; ct 100 deploys on its own (`deploy/`, timer every 5 min, `git merge --ff-only`, only changed stacks). merging to `main` = deploying.
- **never edit files in `/opt/homelab` on the server**: that breaks the ff-only deploy. the one writer there is `deploy/site-sync.sh`, into the gitignored `stacks/site/www/`.
- **site content** comes from a private repo: ct 100 pulls it every 5 min (`site-sync` timer, checkout `/opt/site`, read-only deploy key) and copies only the allowlisted web files. don't copy files into `www/` by hand and don't edit `/opt/site`; change the site repo instead. the repo's name stays out of this public repo.
- **merge without asking** (ci green) when nothing can go down: docs, `.gitignore`, ci, read-only status scripts, small compose changes to non-critical stacks (homepage, uptime-kuma). say afterwards what was merged.
- **ask before merging** anything that can take down the server, dns or the network: the adguard stack (every redeploy = short lan dns outage), the site stack (public site), jellyfin/adguard image bumps, network/firewall/tailscale, `deploy/`. never force-push or rewrite history without asking.
- **delete branches without asking** once their pr is merged and the deploy ran fine (stack healthy): local and remote. ask before deleting unmerged branches.
- **site stack:** always `docker compose up -d --force-recreate` (caddy shares the network namespace of the tailscale sidecar).
- **docker package updates restart every container** (`live-restore: false`): ~1 min without dns. plan them.

## access

| target | command |
|---|---|
| proxmox host | `ssh pve` (root) |
| ct 100 `docker` | `ssh docker`, or `ssh pve 'pct exec 100 -- <cmd>'` |
| ct 101 `hermes` | `ssh hermes`, or `ssh pve 'pct exec 101 -- <cmd>'` |

the `docker` and `hermes` aliases log into the proxmox host and enter their ct through a remote command, so they only work for an interactive shell: `ssh docker "<cmd>"` and `ssh hermes "<cmd>"` fail, and `scp docker:...` / `scp hermes:...` run on the proxmox host, not in the ct (they copy the host's files, or fail when the path doesn't exist there). for one-off commands use `ssh pve 'pct exec <id> -- <cmd>'`; to copy files out of a ct, stream a tar through it, e.g. `ssh -T pve 'pct exec <id> -- tar -C <dir> -cf - .' | tar -C <local-dir> -xf -` (git bash).

## layout on the server

- ct 100: repo checkout at `/opt/homelab`, `/opt/stacks` → `/opt/homelab/stacks`.
- ct 100: site repo checkout at `/opt/site` (remote and deploy key only on the server).
- deploy logs: `journalctl -u homelab-deploy` and `journalctl -u site-sync` (ct 100). agent logs: `journalctl -u hermes-gateway` (ct 101).
- backups: vzdump on `hdd-backups` (`/mnt/hdd/backups/dump`), see `/etc/pve/jobs.cfg`.

## quick status

```bash
ssh pve 'pveversion; pct list; pvesm status; pct exec 100 -- docker ps -a'
ssh pve 'pvesm list hdd-backups | tail -4; lvs pve/data; systemctl --failed --no-legend'
```
