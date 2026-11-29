# current state (as of 2026-11-29)

checked live on the server: the checkout in ct 100, this repo and github `main` are on the same commit; the deploy timer is active, every container is up and healthy.

## hosts
- proxmox host: old office desktop, 2-core cpu with igpu (quick sync), 16 gb ram, ssd (system + ct disks), hdd (media + backups). tailscale on the host.
- ct 100 `docker`: unprivileged debian lxc, nesting + keyctl, igpu render node passed through, hdd media bind mount. runs all docker stacks, the samba share, `unattended-upgrades` (debian security only) and `homelab-deploy.timer`.
- ct 101 `hermes`: unprivileged debian 13 lxc with the hermes agent gateway (systemd, no docker). os updates by hand.

## stacks (ct 100)
| stack | state |
|---|---|
| adguard | running, healthy. upstreams quad9 `dns10` + cloudflare over doh, mode load balancing, bootstrap via quad9. lists: adguard dns filter, adaway, hagezi pro, hagezi threat intelligence feeds. dns is ipv4 only. |
| jellyfin | running, healthy. quick sync transcoding, media read-only. |
| uptime-kuma | running, healthy. monitors every service incl. the public site. |
| homepage | running, healthy. dashboard. |
| site | running. caddy behind a tailscale funnel sidecar, strict csp (no inline scripts). content: `index.html`, `lang-init.js`, `controls.js`, `rain.js` (german/english, theme toggle, rain), source in a private repo, ct 100 pulls it into `www/` every 5 min (`site-sync`). |
| lain | running. discord music bot (lavamusic + lavalink + yt-cipher, youtube via oauth). prefixes `lain` and `tanya`. features: short and category help, repeat/back/last/again, typo hints, youtube fallback offers, 247 mode, server and personal stats (`lain stats`, `lain top`), plain lowercase replies, reacts instead of talking. llm chat is built but **off** (`LLM_URL` not set). |

## agent (ct 101)
- model gemma 4 12b qat via lm studio (vulkan runtime, 64k context) on the gaming pc; lm studio port allowed only from ct 101.
- telegram gateway, allowlisted user only.
- daily status report at 21:00 (cron `homelab-report`, `--no-agent`, read-only forced-command ssh keys). last run ok.

## operations
- backups: nightly vzdump of ct 100 + ct 101 to the hdd, keep the last 7. no off-site copy (accepted risk). host config backed up by hand before host updates.
- updates: renovate opens prs mondays 00:00–05:59 (patch updates grouped), merged by hand. debian security updates automatic in ct 100 only; host, docker packages and ct 101 by hand.
- deploy: merge to `main` → ct 100 pulls within 5 min and redeploys only changed stacks. site content: push to the private site repo's `main` → live within 5 min, no restart.
- file share: samba share `media`, dedicated user, no guest access, mapped as a drive on the windows pc.
