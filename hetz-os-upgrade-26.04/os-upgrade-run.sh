#!/bin/bash
# Phase 1 of the hetz Ubuntu 24.04 -> 26.04 upgrade. Runs as root from a one-shot systemd timer.
# Aborts (no changes) unless the server is healthy and backups are current.
# If the pending 24.04 updates need a restart, it restarts once and os-upgrade-resume.service
# runs this script again with "resume" (do-release-upgrade refuses while a restart is pending).
MODE=${1:-start}
set -u
D=/worksp/server_technical/upgrade-20261208
R=$D/os-upgrade-report.txt
log(){ echo "$(TZ=America/New_York date '+%F %I:%M %p %Z') $*" | tee -a "$R"; }
fail(){ log "ABORTED: $*"; chown ai:ai "$R"; exit 1; }

log "Phase 1 $MODE"
systemctl disable os-upgrade-resume.service 2>/dev/null
if [ "$MODE" = resume ]; then   # let the apps settle after the restart
  for i in $(seq 1 60); do docker ps --format '{{.Status}}' | grep -qE 'health: starting|Restarting' || break; sleep 10; done
fi
grep -q 'VERSION_ID="24.04"' /etc/os-release || fail "not on 24.04"

# Preflight: every app healthy, backups succeeded in the last 30 minutes, disk space.
bad=$(docker ps --format '{{.Names}} {{.Status}}' | grep -E 'unhealthy|Restarting')
[ -z "$bad" ] || fail "unhealthy containers: $bad"
python3 -I - <<'EOF' || fail "no successful backup in the last 30 minutes"
import sqlite3,time,sys
c=sqlite3.connect('file:/opt/backrest/config/oplog.sqlite?mode=ro',uri=True)
n=c.execute("select count(*) from operations where status=3 and snapshot_id!='' and start_time_ms>?",((time.time()-1800)*1000,)).fetchone()[0]
sys.exit(0 if n>=3 else 1)
EOF
[ "$(df --output=avail -BG / | tail -1 | tr -dc 0-9)" -gt 20 ] || fail "less than 20 GB free"

# Recovery copies.
docker ps --format '{{.Names}}|{{.Image}}' | sed -E 's/-2026[0-9]{4}T[0-9]{6}\|/|/' | sort > $D/pre-os-containers.txt
rm -rf $D/pre-os-sources.list.d; cp -a /etc/apt/sources.list.d $D/pre-os-sources.list.d
tar czf $D/pre-os-config.tgz /etc /usr/local/bin /var/spool/cron /home/ai/.config/systemd 2>/dev/null
dpkg --get-selections > $D/pre-os-dpkg-selections.txt
log "Preflight passed; recovery copies saved"
[ "${DRYRUN:-0}" = 1 ] && { log "Dry run: stopping before any change"; chown -R ai:ai $D; exit 0; }

# do-release-upgrade refuses while any 24.04 update is pending, so apply them first.
DEBIAN_FRONTEND=noninteractive apt-get update -q > $D/pre-os-apt.log 2>&1
DEBIAN_FRONTEND=noninteractive apt-get -y -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold -o APT::Get::Always-Include-Phased-Updates=true dist-upgrade >> $D/pre-os-apt.log 2>&1 \
  || fail "applying pending 24.04 updates failed (see pre-os-apt.log)"
n=$(apt list --upgradable 2>/dev/null | tail -n +2 | wc -l)
[ "$n" = 0 ] || fail "$n updates still pending after dist-upgrade"
log "Pending 24.04 updates applied"

if [ -e /var/run/reboot-required ]; then
  [ "$MODE" = resume ] && fail "restart still pending after restarting once"
  cp $D/os-upgrade-resume.service /etc/systemd/system/
  systemctl daemon-reload && systemctl enable os-upgrade-resume.service || fail "could not arm resume"
  log "Restarting once to finish 24.04 updates"; chown ai:ai "$R"; systemctl reboot; exit 0
fi

log "Running do-release-upgrade (non-interactive)"
DEBIAN_FRONTEND=noninteractive do-release-upgrade -f DistUpgradeViewNonInteractive > $D/do-release-upgrade.log 2>&1
rc=$?
grep -q 'VERSION_ID="26.04"' /etc/os-release || fail "do-release-upgrade exit $rc, still on 24.04; NOT restarting"
# Never restart a half-installed system: repair it first, or stop and leave it running.
if [ $rc != 0 ] || [ -n "$(dpkg --audit)" ]; then
  log "WARN exit $rc or unfinished packages; repairing"
  { dpkg --configure -a --force-confold; apt-get -y -o Dpkg::Options::=--force-confold -f install; } >> $D/do-release-upgrade.log 2>&1 < /dev/null
  [ -z "$(dpkg --audit)" ] && apt-get check >/dev/null 2>&1 || fail "26.04 only partly installed; NOT restarting, needs repair"
fi
ls /boot/vmlinuz-7* /boot/initrd.img-7* >/dev/null 2>&1 || fail "new kernel or boot image missing; NOT restarting"
sshd -t || fail "remote login config rejected by the new version; NOT restarting"

cp $D/os-upgrade-postboot.service /etc/systemd/system/
systemctl daemon-reload && systemctl enable os-upgrade-postboot.service
log "Upgrade finished (exit $rc); restarting"
chown ai:ai "$R"
systemctl reboot
