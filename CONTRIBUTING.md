# contributing

this repo is the source of truth for my proxmox homelab. architecture, design decisions and restore steps are in [README.md](README.md), the agent lxc (on trial) in [hermes/README.md](hermes/README.md), rejected ideas and open items in [docs/decisions.md](docs/decisions.md). environment-specific details (ips, hostnames, accounts, inventory) stay out of the repo.

## git and prs

- work on a branch, open a pr, squash-merge it once ci is green (title = pr title), then delete the branch once the deploy ran fine.
- check before pushing, same as ci (`.github/workflows/check.yml`): `docker compose -f stacks/<stack>/compose.yaml config -q` for every changed stack and `shellcheck --severity=warning deploy/*.sh status/*.sh hermes/*.sh`; after the deploy, check the changed service is up.
- no force-push or history rewrite.
- lasting decisions go into this file or `docs/` in the same pr that makes them.
- before proposing an idea, check the rejected list in [docs/decisions.md](docs/decisions.md).

## writing style: lowercase only

everything written in this repo is lowercase: commit messages, pr titles and bodies, issue and review comments, readmes and other docs, headings.
- this includes names and acronyms: proxmox, docker, github, dns, lxc, ci, pr.
- keep the original case only where changing it would break something: code, identifiers (`homelab-deploy`), file names and paths, commands, env vars, urls, and anything inside `backticks` or code blocks.
- commits: conventional commits, lowercase subject, e.g. `fix(site): recreate caddy with the ts sidecar`.

## repo-specific rules

### tech

- one unprivileged docker lxc for all stacks, one stack per folder in `stacks/<service>/`. the one exception is the agent lxc, on trial until 2027-01-14 (why: [docs/decisions.md](docs/decisions.md)).
- every image is pinned to an exact version (or a commit sha for built images); updates only via renovate prs (conventional titles via `:semanticCommits`). no `latest`.
- runtime data (`config/`, `data/`, `conf/`, `work/`, `www/`) and `.env` live only on the server; `.env.example` shows the shape.
- **this repo is public:** never commit ips, lan hostnames, tailnet names, router model, account names, versions of host software, or secrets. those go in `.env` on the server.

### design

- the site is static files only. no inline `<script>` or `onclick=""`: js goes in `.js` files, so the strict csp in `stacks/site/Caddyfile` stays without hashes.
- docs explain the why (design decisions, problems fixed).

### testing

- ci on every pr and on `main`: gitleaks secret scan over the full history, `docker compose config -q` for every stack, and shellcheck on the scripts in `deploy/`, `status/` and `hermes/`.
- after a deploy: `journalctl -u homelab-deploy` clean, `docker ps` healthy, the site answers over https, dns resolves.
- backups: test a restore under a new ct id every few months, always without network and media mount (steps in the readme).

### deploy

- **stacks are gitops.** change files here, open a pr, merge to `main`; the docker lxc deploys on its own (`deploy/`, timer every 5 min, `git merge --ff-only`, only changed stacks). merging to `main` is deploying.
- **never edit files in the server checkout:** that breaks the ff-only deploy. the one writer there is `deploy/site-sync.sh`, into the gitignored `stacks/site/www/`.
- **site content** comes from a private repo, pulled by the `site-sync` timer. change the site repo, never `www/` by hand. the repo's name stays out of this public repo.
- **bot code** (lain, a patched lavamusic) lives in a private repo with its own rules and ci (why: readme). the `lain-sync` timer pulls it to `/opt/lain` and rebuilds the bot; only the stack is here.
- **merged once ci is green:** changes that can't take anything down: docs, `.gitignore`, ci, read-only status scripts, small compose changes to non-critical stacks (homepage, uptime-kuma).
- **merged by hand, at a planned time:** anything that can take down the server, dns or the network: the adguard stack (every redeploy is a short lan dns outage), the site stack (public site), jellyfin, immich and adguard image bumps (jellyfin and immich only with a fresh backup: they have no downgrade), network, firewall, tailscale, the cloudflare tunnel, `deploy/`.
- **site stack:** always `docker compose up -d --force-recreate` (compose does not notice a changed `Caddyfile`). hostname routes are set in the cloudflare dashboard, not here.

### layout on the server

- docker lxc: repo checkout at `/opt/homelab`, `/opt/stacks` → `/opt/homelab/stacks`; site repo checkout at `/opt/site`, bot repo checkout at `/opt/lain`.
- proxmox host: no checkout. installed by hand, so reinstall after a change: `status/status-pve.sh` as `/usr/local/bin/homelab-status`, `status/homelab-report.sh` as `/usr/local/bin/homelab-report`, `deploy/homelab-report.service` and `.timer` in `/etc/systemd/system/`. the chat id is in `/etc/homelab-report.env`, the bot token in `/etc/homelab-report.token` (both `chmod 600`, never in the repo). test: `homelab-report --print` shows the report, `systemctl start homelab-report` sends it.
- docker lxc also runs `heartbeat.timer` (unit files from `deploy/`): outside heartbeat, see the readme.
- logs: `journalctl -u homelab-deploy`, `-u site-sync`, `-u lain-sync` and `-u heartbeat` (docker lxc), `journalctl -u homelab-report` (proxmox host).
