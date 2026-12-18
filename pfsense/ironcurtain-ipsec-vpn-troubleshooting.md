# Home ↔ office IPsec VPN (ironcurtain) — troubleshooting

The 916 home pfSense firewall **ironcurtain** (LAN `10.0.5.0/24`) runs a
site-to-site IPsec tunnel to the Isaac Morris office (`192.168.0.0/22`; the
office NASes are `192.168.3.100` edgesynology1 and `192.168.3.101`
edgesynology2).

- Exact tunnel settings (phase 1, phase 2, firewall and NAT rules):
  [popcre/ai-devops `docs/ironcurtain-iml-ipsec-vpn.md`](https://github.com/popcre/ai-devops/blob/main/docs/ironcurtain-iml-ipsec-vpn.md)
- Full incident record of the December 2026 outage:
  [popcre/ai-devops `docs/ironcurtain-ipsec-enc0-nat-incident-2026-12-18.md`](https://github.com/popcre/ai-devops/blob/main/docs/ironcurtain-ipsec-enc0-nat-incident-2026-12-18.md)
- Pre-shared key, office public address, and identity are kept in 1Password
  (`vibe_coding`) as "IPsec pre-shared key - ironcurtain 916 to Isaac Morris
  office (IML site-to-site, production)". They are never written in this public repo.
- How to get into the firewall: [`ironcurtain-access.md`](ironcurtain-access.md)

## Symptom: tunnel shows "established" but home can't reach the office

What it looks like: Status › IPsec (or `swanctl --list-sas`) shows phase 1
ESTABLISHED and phase 2 INSTALLED. The byte counters even keep rising. But
from a home computer, `ping 192.168.3.100` times out, and so do Synology Drive
and file shares. Things the office starts toward home still work.

### Check this first (takes one minute, over SSH to ironcurtain)

```sh
pfctl -sn | grep enc0          # should print NOTHING
pfctl -si | grep map-failed     # run twice while pinging from home; must not climb
netstat -s -p ipsec | grep "invalid outbound"   # same: must not climb
```

If `pfctl -sn | grep enc0` prints a rule like
`nat on enc0 inet all -> (enc0) ...`, and `map-failed` climbs while you ping,
that is the December 2026 fault. Go to **Fix** below.

### Fix

Firewall › NAT › Outbound. Keep the mode on **Hybrid**. **Disable** the
manual rule whose interface is **IPsec** (translation "WAN address"), then
click Save and Apply. Then ping `192.168.3.100` from a home computer. It
should answer within a second.

Do not delete or re-enable that rule. The office accepts home addresses
(`10.0.5.x`) unchanged, so no NAT is needed on the VPN.

### If that wasn't it

1. **Is the tunnel up?** Status › IPsec. If it is not established, compare the
   settings with the settings record linked above. Both ends must match:
   AES-256 / SHA-256 / DH 14. Phase 1 lifetime is 86400 s and phase 2 is 28800 s.
2. **Rekey.** Status › IPsec › Disconnect, then Connect. Or over SSH:
   `swanctl --rekey --ike con1 --reauth`. This fixes stale or mismatched keys.
   In that case `netstat -s -p esp` shows decryption or "no TDB" drops.
3. **Do packets leave home?** On ironcurtain run `tcpdump -ni enc0 icmp`
   while pinging from home. The pings should appear. Then run
   `tcpdump -ni igc0 esp`: encrypted packets should go out to the office.
   If they show on enc0 but no matching ESP leaves igc0, the firewall
   is dropping them. Check the NAT counters above.
4. **Do they arrive at the office?** The office NAS can be checked through
   the synology-monitor connector. Look at `/proc/net/snmp` (the `InEchos`
   column), which goes up when pings arrive.

Do not ping from the firewall's own shell. It returns "Permission denied" even
when the tunnel works. Always test from a home computer.

## Incident: 2026-12-16 to 2026-12-18 — upgrade turned a NAT rule into a packet drop

**What happened.** ironcurtain was upgraded from pfSense 2.8.1 to 2.9.2 on the
evening of 2026-12-16. Afterward, no home computer could start a connection
to the office, although the tunnel showed established. The office side was not
changed.

**Cause.** A manual outbound NAT rule on the IPsec (enc0) interface had been in
place since November 2023, with translation set to "WAN address". On 2.9.2 the
same setting is generated as `nat on enc0 -> (enc0)`. That points at the enc0
interface's own address, and enc0 has no address. pf therefore failed every
translation (`map-failed`, about 188,000 by the time it was found) and silently
dropped each new connection from home. Office-started connections were
unaffected because pf does not apply NAT to their return packets, which is why
the tunnel looked healthy.

**How it was found.** The tunnel, settings and keys were ruled out: a rekey
changed nothing. The office NAS showed the pings never arrived. On ironcurtain
the pings were visible entering enc0 but no encrypted packet left the WAN. The
`map-failed` counter and the IPsec "invalid outbound packets" counter matched
almost exactly and rose with each ping.

**Fix.** The rule was disabled on 2026-12-18 at about 12:15 PM EST, not deleted.
Its description explains why. Ping and Synology Drive (TCP 6690) to
`192.168.3.100` worked immediately.

**After any future pfSense upgrade:** run the three checks above and ping
`192.168.3.100` from a home computer before calling the upgrade done.
