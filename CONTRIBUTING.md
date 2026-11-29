# contributing

this repo is the source of truth for my proxmox homelab. architecture, design decisions and restore steps are in [README.md](README.md), the agent lxc in [hermes/README.md](hermes/README.md), rejected ideas and open items in [docs/decisions.md](docs/decisions.md). environment-specific details (ips, hostnames, accounts, inventory) stay out of the repo.

## git and prs

- work on a branch, open a pr, squash-merge it once ci is green (title = pr title), then delete the branch.
- lasting decisions go into this file or `docs/` in the same pr that makes them.
- before proposing an idea, check the rejected list in [docs/decisions.md](docs/decisions.md).

## writing style: lowercase only

everything written in this repo is lowercase: commit messages, pr titles and bodies, issue and review comments, readmes and other docs, headings.
- this includes names and acronyms: proxmox, docker, github, dns, lxc, ci, pr.
- keep the original case only where changing it would break something: code, identifiers (`homelab-deploy`), file names and paths, commands, env vars, urls, and anything inside `backticks` or code blocks.
- commits: conventional commits, lowercase subject, e.g. `fix(site): recreate caddy with the ts sidecar`.

## tech

- one unprivileged docker lxc for all stacks, one stack per folder in `stacks/<service>/`. the agent has its own lxc.
- every image is pinned to an exact version (or a commit sha for built images); updates only via renovate prs. no `latest`.
- runtime data (`config/`, `data/`, `conf/`, `work/`, `ts-state/`, `www/`) and `.env` live only on the server; `.env.example` shows the shape.
- **this repo is public:** never commit ips, lan hostnames, tailnet names, router model, account names, versions of host software, or secrets. those go in `.env` on the server.
- **lain (discord bot):** all code changes go into the upstream lavamusic checkout at the sha pinned in `stacks/lain/lavamusic/Dockerfile` and ship as `stacks/lain/lavamusic/lain.patch`; new code under `src/lain/`, every touched upstream line gets a `// lain:` comment. replies are plain text, lowercase, quiet, never ping (`allowedMentions: { parse: [] }`); reacts instead of talking where possible. recorder and stat writes are fire-and-forget and never block the player.

## design

- the site is static files only. no inline `<script>` or `onclick=""`: js goes in `.js` files, so the strict csp in `stacks/site/Caddyfile` stays without hashes.
- docs explain the why (design decisions, problems fixed).

## testing

- ci on every pr and on `main`: gitleaks secret scan over the full history, `docker compose config -q` for every stack, and shellcheck on the scripts in `deploy/`, `status/` and `hermes/`.
- lain: ci (`.github/workflows/lain.yml`, on changes under `stacks/lain/lavamusic/`) builds the builder image (the patch applies on the pinned sha, bun build), then runs `node_modules/.bin/tsc --noEmit -p .` and `bun test` in it with dummy `TOKEN`, `CLIENT_ID` and `NODES` (the config schema needs them).
- after a deploy: `journalctl -u homelab-deploy` clean, `docker ps` healthy, the site answers over https, dns resolves.
- backups: test a restore under a new ct id every few months (see the readme).

## deploy

- **stacks are gitops.** change files here, open a pr, merge to `main`; the docker lxc deploys on its own (`deploy/`, timer every 5 min, `git merge --ff-only`, only changed stacks). merging to `main` is deploying.
- **never edit files in the server checkout:** that breaks the ff-only deploy. the one writer there is `deploy/site-sync.sh`, into the gitignored `stacks/site/www/`.
- **site content** comes from a private repo, pulled by the `site-sync` timer. change the site repo, never `www/` by hand. the repo's name stays out of this public repo.
- **merged once ci is green:** changes that can't take anything down: docs, `.gitignore`, ci, read-only status scripts, small compose changes to non-critical stacks (homepage, uptime-kuma).
- **merged by hand, at a planned time:** anything that can take down the server, dns or the network: the adguard stack (every redeploy is a short lan dns outage), the site stack (public site), jellyfin and adguard image bumps, network, firewall, tailscale, `deploy/`. no force-push or history rewrite.
- branches are deleted once their pr is merged and the deploy ran fine.
- **site stack:** always `docker compose up -d --force-recreate` (caddy shares the network namespace of the tailscale sidecar).
- **docker package updates restart every container** (`live-restore: false`): about a minute without dns. plan them.

## layout on the server

- docker lxc: repo checkout at `/opt/homelab`, `/opt/stacks` → `/opt/homelab/stacks`; site repo checkout at `/opt/site`.
- logs: `journalctl -u homelab-deploy` and `journalctl -u site-sync` (docker lxc), `journalctl -u hermes-gateway` (agent lxc).
