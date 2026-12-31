# hermes: self-hosted ai agent

> retired on 2026-12-23, back since 2026-12-31 with a better model. why: [docs/decisions.md](../docs/decisions.md#why-hermes-is-back).

[hermes agent](https://github.com/NousResearch/hermes-agent) (nous research) running in its own lxc on the proxmox host, reachable from my phone through a private telegram bot. the model runs **locally on my main pc** via lm studio: no cloud llm, no api costs, prompts never leave the house.

## how it fits together

```mermaid
flowchart LR
  tg[telegram app<br>on phone] <-->|bot api| tgapi[(telegram)]
  subgraph pve[proxmox ve]
    subgraph ct[lxc 'hermes' · debian 13 · unprivileged]
      gw[hermes gateway<br>systemd service]
    end
  end
  gw <-->|outbound polling, https| tgapi
  gw -->|openai-compatible api<br>lan only, :1234| lms
  subgraph pc[main pc · windows]
    lms[lm studio server<br>ternary bonsai 2.5 27b on gpu]
  end
```

| part | where | role |
|---|---|---|
| hermes agent + gateway | dedicated lxc (debian 13) | agent runtime, memory, skills, telegram connector |
| lm studio | my main pc | serves the model through its openai-compatible endpoint |
| model | `ternary-bonsai-2.5-27b-mtp` (prism-ml, `Q2_0` with draft head, 7.9 gb, plus image file) | fits fully in 16 gb vram at 64k context with a 4-bit kv cache, 13.2 gb in use with desktop apps open; about 62 tok/s, 42 to 45 with the draft head off; a 12k-token log is read in 18 s. *draft mtp* must be on in the model's load settings. only the agent uses it |
| telegram bot | telegram | chat interface from anywhere, no port forwarding |

## runtime benchmark (lm studio)

measured with the first model, a gemma 4 12b (~380 tokens output, 32k context, all 48 layers on gpu, thinking off):

| runtime | generation | time to first token |
|---|---|---|
| **vulkan llama.cpp** | **58.9 tok/s** | **0.09 s** |
| rocm llama.cpp | 49.0 tok/s | 11.7 s |

**vulkan** is used: ~17 % faster and no warm-up delay. rocm was uninstalled.

## thinking

stays **on** (measured 2026-12-31 on `ternary-bonsai-2.5-27b`). without it, 8080+9090+1234 came out as 29514 instead of 18404.

- the effort (`agent.reasoning_effort` in `config.yaml`) is on `medium`. the model knows `medium` and `xhigh` (its default); `low` isn't supported and behaves close to `xhigh` ([model card](https://huggingface.co/prism-ml/Ternary-Bonsai-2.5-27B-GGUF)). measured, `medium` and `low` are equally slow: the same growth question took 440 to 1314 tokens on `medium` and 563 to 652 on `low`, and a harder one hit a 1500 token limit on both. so `medium` is set because it is supported, not because it is faster. `none` gives the wrong answer above.
- one `low` answer to the same sum was wrong in a first single try, so numbers that matter are better computed with a tool than in the model's head.
- a short reply takes about 20 s when lm studio has to load the model first; a task with several tool calls (read two files, add up with python, write, read back) took 16 s.

## design decisions

- **separate lxc, not inside the docker lxc.** the agent can execute commands and edit files; keeping it in its own container limits the blast radius and lets me snapshot/restore it independently.
- **inference on the main pc, not on the server.** the server has a 2-core cpu and an igpu, useless for llms. the pc's 16 gb gpu runs a 27b model at interactive speed. trade-off: the agent only answers while the pc is on (accepted; it's a personal assistant, not a 24/7 service).
- **telegram via outbound polling:** the gateway connects out to telegram, so nothing is exposed to the internet and it works behind ds-lite/cgnat, same as the website.
- **access locked down:** the gateway denies every user that isn't on the allowlist (`TELEGRAM_ALLOWED_USERS`, numeric user id, not @username). bot token and allowlist live in `~/.hermes/.env` on the container, never in this repo.
- **no lan access:** the proxmox firewall sits outside the lxc, so the agent can't switch it off. it may reach lm studio, dns, ssh for the read-only status check and the internet over ipv4; the rest of the lan, the tailnet and all ipv6 are rejected.
  - it filters this one lxc (`/etc/pve/firewall/<ctid>.fw`, needs `firewall=1` on its network card). the datacenter switch has to be on with every policy on `ACCEPT`, and the host's own firewall is off in `host.fw`; the default policy would lock me out of the host.
  - ipv6 is off completely because the provider changes the lan prefix. `precedence ::ffff:0:0/96 100` in the lxc's `/etc/gai.conf` makes programs use ipv4 first, otherwise each new connection waits for a timeout.
- **lm studio reachable from the agent lxc only:** the windows firewall allows the api port from its fixed address and nothing else; lm studio's own broad allow rules are disabled.
- **in the daily (evening) proxmox backup:** agent memory, skills and config are restorable.

## setup (summary)

1. **lm studio (pc):** set the model's default **context length to at least 64k** (`65536`). hermes refuses to run below 64,000 tokens, and just-in-time loading uses the model's default settings. then start the server on port `1234`, enable *serve on local network*, *just-in-time model loading* and *run llm server on login*. check from the lxc:
   ```bash
   curl -s http://<pc-lan-ip>:1234/v1/models
   ```
   lm studio answers a request for a model it doesn't have with the one it has, so check the id in `config.yaml` after changing the model.
2. **lxc:** debian 13 template, unprivileged, onboot. install hermes with the official installer, then point it at lm studio:
   ```bash
   hermes model            # → LM Studio / Custom endpoint → http://<pc-lan-ip>:1234/v1
   hermes config set timezone Europe/Berlin   # cron schedules use this
   hermes -z "Reply exactly HERMES_OK"
   ```
3. **telegram:** create a bot with @botfather, get my numeric id from @userinfobot, then:
   ```bash
   hermes gateway setup    # select Telegram, paste token + allowed user ID
   hermes gateway install  # as root: system service hermes-gateway.service
   ```
4. service and logs:
   ```bash
   systemctl restart hermes-gateway
   journalctl -u hermes-gateway -f   # or: hermes logs
   ```
5. **scheduled jobs:** `hermes cron list`, `hermes cron edit <id> --schedule "0 20 * * *"`, `hermes cron run <id>` to test.

see [`config.example.yaml`](config.example.yaml) and [`.env.example`](.env.example) for the non-secret shape of the config.

## daily status report

not hermes' job any more: [deploy/homelab-report.timer](../deploy/homelab-report.timer) on the proxmox host sends it. the old cron job `homelab-report` in hermes is **paused**; resuming it would send the report twice.

- before starting the lxc after a longer break, check that the job is still paused: hermes catches up on missed runs (`cron.catch_up_missed`).
- [`homelab-report.example.sh`](homelab-report.example.sh) is that old script, kept for reference.
- the agent's ssh key is accepted by the docker lxc and the proxmox host only with a forced command (`restrict,command="…"` in `authorized_keys`). whatever the model types, the hosts only ever run [`status/status-docker.sh`](../status/status-docker.sh) / [`status/status-pve.sh`](../status/status-pve.sh). changes to the servers go through reviewed pull requests.
