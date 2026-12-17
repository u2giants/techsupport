# Handoff — pfSense ironcurtain Tailscale grouping

1. **Goal:** put the office pfSense firewall's Tailscale node into what Albert calls "group3".
2. **Done:** GUI fixed by reboot; 916-alien key on admin; SSH LAN-only + over Tailscale; node `pfsense-ironcurtain` (100.98.31.99) joined, tagged `tag:ci`. Verified SSH on both paths. Record: https://github.com/u2giants/techsupport/blob/main/pfsense/ironcurtain-access.md and 1Password entry named there.
3. **Open:** "group3" is not a group or tag in the tailnet ACL (checked 2026-12-17). Need Albert's meaning.
4. **Tried/failed:** MCP OAuth client ("tailscale Trust credentials for MCP server") can only read devices/policy and mint keys for no tag; CI OAuth client mints only `tag:ci`. Browser Tailscale sign-in page was not logged in.
5. **Blocker:** changing tags/ACL needs a Tailscale admin login or an OAuth client with `devices:core` + `policy_file` write — none in the vault.
6. **Next action:** get Albert's definition of group3; then add tag to ACL tagOwners and retag the node (re-join with a key for that tag, or set tags via API with a write-scoped client).
7. **Verify:** Tailscale device list shows the node with the intended tag; `ssh admin@100.98.31.99` still works.
8. **Risk:** retagging changes which ACL rules apply; re-check SSH from 916-alien afterward.
9. **Owner:** next AI session; business question to Albert.
