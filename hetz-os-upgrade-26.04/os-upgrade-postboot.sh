#!/bin/bash
# Phase 2 of the hetz 26.04 upgrade: runs once on the first boot after the upgrade, then disarms itself.
set -u
D=/worksp/server_technical/upgrade-20261208
R=$D/os-upgrade-report.txt
log(){ echo "$(TZ=America/New_York date '+%F %I:%M %p %Z') $*" | tee -a "$R"; }
systemctl disable os-upgrade-postboot.service
log "Phase 2 start: $(. /etc/os-release; echo $PRETTY_NAME), kernel $(uname -r)"

# Re-enable third-party sources the upgrade turned off, moving per-release ones to resolute.
for f in /etc/apt/sources.list.d/*.list.disabled; do   # 26.04 renames .list files it turns off
  [ -e "$f" ] && mv "$f" "${f%.disabled}"
done
for f in /etc/apt/sources.list.d/*; do
  case "$f" in */ubuntu.sources) continue;; esac
  sed -i -E 's/^# ?(deb )/\1/; /^Enabled: *no/d; s/\bnoble(-pgdg)?\b/resolute\1/g' "$f"
done
rm -f /etc/apt/sources.list.d/*.distUpgrade /etc/apt/sources.list.d/*.save
DEBIAN_FRONTEND=noninteractive apt-get update -q > $D/post-apt-update.log 2>&1 || log "WARN apt update errors (see post-apt-update.log)"
DEBIAN_FRONTEND=noninteractive apt-get -y -o Dpkg::Options::=--force-confold full-upgrade > $D/post-apt-upgrade.log 2>&1 \
  && log "Third-party packages updated" || log "WARN apt full-upgrade failed (see post-apt-upgrade.log)"

# Rebuild the Python tools (Python 3.14).
sudo -u ai -H bash -lc "$D/rebuild-python-tools.sh" > $D/post-rebuild.log 2>&1
log "Python tool rebuild finished (see post-rebuild.log)"

# Verify: wait up to 10 minutes for all apps to be up and healthy.
for i in $(seq 1 60); do
  docker ps --format '{{.Status}}' | grep -qE 'health: starting|Restarting' || break; sleep 10
done
docker ps --format '{{.Names}}|{{.Image}}' | sed -E 's/-2026[0-9]{4}T[0-9]{6}\|/|/' | sort > $D/post-os-containers.txt
missing=$(comm -23 $D/pre-os-containers.txt $D/post-os-containers.txt)
bad=$(docker ps --format '{{.Names}} {{.Status}}' | grep -E 'unhealthy|starting|Restarting')
fails=0
[ -z "$missing" ] && log "OK all apps running ($(wc -l < $D/post-os-containers.txt))" || { log "FAIL missing apps: $missing"; fails=1; }
[ -z "$bad" ] && log "OK all apps healthy" || { log "FAIL unhealthy: $bad"; fails=1; }
for s in docker tailscaled cloudflared-coolify headroom headroom-zcode zcode-headroom-tls fail2ban ssh; do
  systemctl is-active -q $s && log "OK service $s" || { log "FAIL service $s"; fails=1; }
done
for p in 8787 8788; do
  c=$(curl -s -o /dev/null -m 10 -w '%{http_code}' http://HETZ_TAILSCALE_IP:$p/)
  [ "$c" != 000 ] && log "OK headroom :$p answers $c" || { log "FAIL headroom :$p no answer"; fails=1; }
done
c=$(curl -s -o /dev/null -m 15 -w '%{http_code}' http://localhost:8000/login)
[ "$c" = 200 ] && log "OK Coolify login page" || { log "FAIL Coolify login page $c"; fails=1; }
tailscale status > /dev/null 2>&1 && log "OK tailscale connected" || { log "FAIL tailscale"; fails=1; }
[ $fails = 0 ] && log "RESULT: upgrade complete, all checks passed" || log "RESULT: upgrade done, $fails-or-more checks FAILED, needs repair"
chown -R ai:ai $D
