# HANDOFF — hetz Ubuntu 24.04 → 26.04 upgrade (2026-12-24 00:48Z, hetz/claude)

Base URL for files below: https://github.com/u2giants/techsupport/blob/main/hetz-os-upgrade-26.04/
(PR branch until merged: `handoff/hetz-ubuntu-26-04-upgrade`).

## 0. ⚠️ BUSINESS DECISIONS ONLY THE OWNER CAN MAKE
- **When to run the upgrade.** Albert said "Tonight after hours" on 2026-12-09.
  That go-ahead was used by three runs (Dec 9, 10, 11) that all stopped before
  changing anything. After 12 days I treated it as stale and asked again on
  2026-12-20; no answer yet. Plain-words question for Albert: "The server
  upgrade is fully rehearsed. It takes about 45 minutes with two short outages
  of your websites. Should I run it tonight at 11 PM EST, or another night?"
  If he waits: nothing breaks; the server stays on Ubuntu 24.04 (supported
  until 2029). Recommendation: a weeknight at 11 PM EST.

## 1. What this application is
"hetz" is POP's main Hetzner server: Coolify and all Docker apps (admin,
cleanup, crm, dam, pm, mcp, mon sites), backrest backups every 15 minutes to
DO Spaces, the two Headroom AI proxies (ports 8787, 8788), Tailscale, and the
AI work sessions themselves (this chat ran ON the server being upgraded).

## 2. What we set out to do this session, and why
Albert asked (Dec 8) to update Coolify and all software, then to check whether
the major OS upgrade (Ubuntu 26.04, Python 3.12 → 3.14, kernel 6.8 → 7.0) is
safe, prepare the AI tools that need rebuilding, and run it after hours.
Coolify (4.7.10, latest at the time) and 50 system updates were done Dec 8 and
the server restarted cleanly at 10:00 PM EST. The OS upgrade is NOT done.

## 3. Current state — what is true right now (checked 2026-12-23 7:48 PM EST)
- Ubuntu 24.04.5, kernel 6.8.0-155. No upgrade timer or unit is scheduled.
- Scripts (in this folder; the runnable copies are on hetz in
  `/worksp/server_technical/upgrade-20261208/`, which has the real Tailscale IP
  where these copies say `HETZ_TAILSCALE_IP`):
  - `os-upgrade-run.sh` — phase 1 (root). Preflight (all containers healthy,
    ≥3 backups in 30 min, >20 GB free), recovery copies, apply pending updates
    incl. phased, restart once via `os-upgrade-resume.service` if a restart is
    pending, `do-release-upgrade`, restart only if 26.04 + clean dpkg + new
    kernel/initrd + `sshd -t` OK, then arm phase 2. `DRYRUN=1` stops before
    changes (last dry run passed 2026-12-20 1:37 PM EST).
  - `os-upgrade-postboot.sh/.service` — phase 2 on first boot: restore
    `.list.disabled` sources, noble→resolute, full-upgrade, run
    `rebuild-python-tools.sh`, check sites/services/headroom/Coolify/Tailscale,
    write `os-upgrade-report.txt` ending in `RESULT:`.
  - `rebuild-python-tools.sh`, `py-user-top.txt` — Python tool rebuild list.
  - `ubuntu-26.04-readiness.md` — the full plan and findings.
- Full rehearsal in a container with this server's 953 repo packages passed
  on 2026-12-20 (exit 0, clean audit, vendor sources moved, sshd config ok,
  Python tools incl. headroom 0.46.0 working on 3.14).

## 4. Everything we tried that did NOT work
- Dec 9 run: aborted, "install all available updates first".
- Dec 10 run: aborted, one phased update (tmux) still pending.
- Dec 11 run: aborted, "reboot required" after libc6/dbus updates.
  All three fixed in the script; logs/reports are in the hetz folder
  (`*-aborted.txt`, `*-aborted.log`).

## 5. Root causes and key findings
- `do-release-upgrade` has exactly two early gates: pending updates and a
  pending restart. The script now clears both.
- 26.04 renames disabled third-party sources to `.list.disabled`; phase 2
  handles that (found only by rehearsal).
- Only 3 packages are removed by the upgrade (keyboxd, libxmlsec1t64,
  libxmlsec1t64-openssl). Docker and Tailscale are kept.
- No Hetzner Cloud API token exists in 1Password, so no whole-server snapshot.
  Recovery = backrest backups, `pre-os-config.tgz`, Hetzner rescue system.

## 6. Exact next steps
1. Get Albert's time (section 0). Do not run without it.
2. Re-run the dry run as root: `DRYRUN=1 /worksp/server_technical/upgrade-20261208/os-upgrade-run.sh`.
3. Schedule: `sudo systemd-run --unit=os-upgrade-<date> --on-calendar='<YYYY-MM-DD> 23:07:00 America/New_York' --timer-property=Persistent=false /worksp/server_technical/upgrade-20261208/os-upgrade-run.sh`.
4. Create a one-time cloud outside check about 1 hour later (Claude cloud
   routine, environment `env_018wbapspr47aS6jRN3QS2gg`, repo popcre/ai-devops):
   check the sites against the baseline (admin, cleanup, crm, dam, pm, mcp 200;
   mon 307; oracle-brain was already 404) and open an issue only on failure.
5. Next morning: read `os-upgrade-report.txt`, confirm `RESULT:` line, run
   `lsb_release -ds` (expect 26.04.1), check sites, headroom 8787/8788, backups.
Done when: server on 26.04, all sites match baseline, report says success.

## 7. Constraints and gotchas in force
- The session running the upgrade is on the same server: it will be cut off
  by the restarts. That is why phase 2 runs unattended and a cloud check watches.
- Never replace OS binaries by hand; production is read-only except this
  authorized upgrade. Times in EST.

## 8. Access and environment
Run on hetz as the `ai` user with sudo. No secrets needed. The cloud routine
uses the existing Claude cloud environment above.

## 9. Open questions and risks
- Not covered by rehearsal: real boot, networking, live containers, and
  LibreOffice 26.8 / supabase CLI / hc-utils (installed outside any repo).
- Separate finding, not investigated: a failed unit
  `popcrm-worker-failure-notify@popcrm-outlook-ingest.service` (POP CRM failure
  email notifier) was seen on 2026-12-20. Belongs to the POP CRM job, not this one.
- `oracle-brain` site answers 404 (503 earlier); was failing before any upgrade
  attempt; not part of this job.
