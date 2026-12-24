#!/bin/bash
# Run as user ai right after the Ubuntu 26.04 upgrade (Python 3.12 -> 3.14).
# Rebuilds every Python tool that the upgrade breaks, then checks the services that depend on them.
set -u
dir=/worksp/server_technical/upgrade-20261208
cd "$HOME"

echo "== pipx tools (headroom-ai, git-filter-repo)"
pipx reinstall-all

echo "== uv tool (mcp-server-shell)"
uv tool upgrade --reinstall mcp-server-shell || true

echo "== pip --user tools (ansible-lint, ruff, pytest, ...)"
# Ubuntu 26.04 blocks plain pip --user (PEP 668); --break-system-packages keeps the old behaviour for the user site only.
pip install --user --break-system-packages -r "$dir/py-user-top.txt"

echo "== devops-mcp local dev venv"
(cd /worksp/devops-mcp && rm -rf .venv && uv sync)

echo "== restart and check dependent services"
sudo systemctl restart headroom headroom-zcode zcode-headroom-tls
sleep 5
systemctl is-active headroom headroom-zcode zcode-headroom-tls
for p in 8787 8788; do curl -s -o /dev/null -w "headroom :$p -> %{http_code}\n" "http://HETZ_TAILSCALE_IP:$p/" ; done
headroom --version; git-filter-repo --version; ansible-lint --version | head -1; ruff --version; pytest --version
