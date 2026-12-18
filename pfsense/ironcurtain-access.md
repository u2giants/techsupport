# Office pfSense firewall "ironcurtain" — admin access

- Web GUI: https://10.0.5.1 (LAN only)
- SSH: `admin@10.0.5.1` (LAN) or `admin@100.98.31.99` (Tailscale node `pfsense-ironcurtain`), key `916-alien`
- SSH is **not** reachable from WAN. Tailscale firewall rule allows only TCP 22 to the firewall itself.
- Full setup record: 1Password `vibe_coding` → "pfSense firewall ironcurtain - SSH and Tailscale access setup (10.0.5.1, LAN + Tailscale)"

## Known issue: home can't reach the office over the VPN after an upgrade
See [`ironcurtain-ipsec-vpn-troubleshooting.md`](ironcurtain-ipsec-vpn-troubleshooting.md).
After the 2026-12-16 upgrade, an outbound NAT rule on the IPsec interface silently dropped all home-to-office traffic.
The rule was disabled on 2026-12-18 and must stay disabled.

## Known issue: GUI 502 after an upgrade
After a pfSense upgrade (2026-12-17) the GUI returned 502 because PHP-FPM did not start.
A reboot fixed it. With SSH now available, try first:
`/usr/local/sbin/pfSsh.php playback svc restart php-fpm` (or console menu option 16).

## Open
- Tailscale node is tagged `tag:ci` (only tag our stored OAuth client may assign). Albert asked for "group3",
  which does not exist in the tailnet ACL. Retagging needs a Tailscale admin login.
