# goals

working means: the services at home are up when someone uses them, stay patched, and the data comes back after a failure.

| part | number | today | target | how to measure |
|---|---|---|---|---|
| **whole project** | services up in uptime kuma over 30 days | 7 of 7 at 99% or more, lowest 99.95% (2026-12-29; three of them have less than 30 days of data) | 99% or more each | uptime kuma, 30-day uptime per monitor |
| public site | http status of the public site | 200 (2026-12-29) | 200 | `curl -s -o /dev/null -w '%{http_code}' https://13c37.dev` |
| updates | open update prs | 2 (2026-12-29) | 0 a week after they open | `gh pr list -R 13c37/homelab --state open` |
| restore | last successful test restore | not measured, needs server access and a dated record | within the last 3 months | restore steps in the readme |
