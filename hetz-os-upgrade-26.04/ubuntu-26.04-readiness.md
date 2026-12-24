# hetz: Ubuntu 24.04 → 26.04 readiness (checked 2026-12-09 11:05 AM EST)

Verdict: safe to do, with preparation. Nothing found blocks it.

## Checked and fine
- All vendor package sources publish 26.04 ("resolute") builds, or use
  release-independent builds: Docker, Tailscale, Azure CLI, PostgreSQL clients,
  Hetzner mirror and security, plus Google Cloud SDK, Chrome, 1Password,
  Cloudflare, GitHub CLI and NodeSource (Node 26).
- Coolify's docs list Ubuntu LTS as supported. 26.04 isn't named yet, and no
  reported problems were found. Coolify runs entirely in Docker.
- Disk 99 GB free, RAM 30 GB. No snaps pending.

## Will break unless redone (Python 3.12 → 3.14)
Prepared on 2026-12-09: `rebuild-python-tools.sh` rebuilds everything below.
`py-user-top.txt` and `py-user-freeze.txt` hold the saved package lists.
- `headroom-ai` 0.41.0 (pipx). The `headroom` (port 8787) and `headroom-zcode`
  (port 8788) services depend on it. Before the upgrade, both ports answer 421.
- `git-filter-repo` (pipx).
- `pip --user` tools: ansible-lint, ruff, pytest, pglast, openpyxl, python-docx,
  PyNaCl, websocket-client (plus their dependencies).
- `/worksp/devops-mcp/.venv`: local development copy only. The live devops-mcp
  runs in Docker and is unaffected.
- Unused, rebuilt anyway or left alone: `mcp-server-shell` (uv tool, not
  configured anywhere); `gemini-mcp` (service disabled, venv left as is).
- `zcode-headroom-tls` uses only Python's standard library. The script restarts
  and checks it.
- hiclaw is deprecated. Its oauth2-proxy container was removed 2026-12-09 and
  needs no attention.

## Status 2026-12-20 (NOT scheduled)
Runs on Dec 9, 10 and 11 each aborted before any 26.04 change: updates pending,
a phased update, then a restart pending. Those are the only two start gates in
`/usr/bin/do-release-upgrade`; the script now clears both, restarting once if needed
and continuing through `os-upgrade-resume.service`.
Full rehearsal in a container with this server's repo packages passed (exit 0, clean
dpkg audit, vendor sources and packages moved to resolute, sshd config accepted,
Python tools installed on 3.14). It found that 26.04 renames disabled `.list` files
to `.list.disabled`; phase 2 now handles that. Not covered by the rehearsal: the real
boot, networking, live containers, and LibreOffice/supabase/hc-utils (not in any repo).
To schedule: `systemd-run --on-calendar=... os-upgrade-run.sh` as root.

## Procedure (automated)
A one-shot timer runs `os-upgrade-run.sh` (phase 1) as root:
1. Preflight: aborts with no changes unless all apps are healthy, at least 3
   backrest backups succeeded in the last 30 minutes, and more than 20 GB is free.
   A dry run passed at 12:54 PM EST.
2. Saves recovery copies: `pre-os-config.tgz` (/etc, /usr/local/bin, crontabs),
   the sources, the dpkg selections and the container list.
3. Arms `os-upgrade-postboot.service` and restarts only after `do-release-upgrade`
   finished, packages are clean, the new kernel exists and sshd accepts its config.
   Otherwise it leaves the server running.
Phase 2 (`os-upgrade-postboot.sh`, first boot, disarms itself): re-enables the
third-party sources (noble→resolute), runs apt full-upgrade, runs
`rebuild-python-tools.sh`, then checks every app, the key services, headroom
8787/8788, the Coolify login page and Tailscale.
Results: `os-upgrade-report.txt`; the final line starts with `RESULT:`.

Cancel before it runs: `sudo systemctl stop` the timer.

Recovery: no Hetzner Cloud API token is stored, so no whole-server snapshot
is taken. Recovery relies on the backrest backups every 15 minutes (Coolify
config, database dumps, Docker volumes, kept on DO Spaces), `pre-os-config.tgz`
on disk, and the Hetzner rescue system if the server won't boot.
