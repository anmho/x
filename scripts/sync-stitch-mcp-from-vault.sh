#!/usr/bin/env bash
# Inject STITCH_API_KEY from Vault into local-only MCP harness configs.
# Does not modify git-tracked x/.mcp.json or x/.codex/config.toml (use mcp-stitch there).
set -euo pipefail

export VAULT_ADDR="${VAULT_ADDR:-https://vault.anmho.com}"
VAULT_BIN="${VAULT_BIN:-/opt/homebrew/bin/vault}"

STITCH_API_KEY="$("$VAULT_BIN" kv get -mount=secret -field=stitch.api_key prod/providers/google/stitch)"
export STITCH_API_KEY
export GOOGLE_CLOUD_PROJECT="${GOOGLE_CLOUD_PROJECT:-anmho-infra-prod}"

exec python3 <<'PY'
import json, os, re
from pathlib import Path

key = os.environ["STITCH_API_KEY"].strip()
gcp = os.environ["GOOGLE_CLOUD_PROJECT"]

def patch_json(path: Path, server: str):
    data = json.loads(path.read_text())
    srv = data.setdefault("mcpServers", {}).setdefault(server, {})
    srv["command"] = "/Users/andrewho/.local/bin/mcp-stitch"
    srv["args"] = srv.get("args") or []
    if path.name in {".mcp.json", "mcp.json"}:
        srv["type"] = srv.get("type") or "stdio"
    srv["env"] = {"STITCH_API_KEY": key, "GOOGLE_CLOUD_PROJECT": gcp}
    path.write_text(json.dumps(data, indent=2) + "\n")
    print(f"updated {path}")

patch_json(Path.home() / ".cursor/mcp.json", "stitch")

claude_path = Path.home() / ".claude.json"
claude = json.loads(claude_path.read_text())
st = claude.setdefault("mcpServers", {}).setdefault("stitch", {})
st.update({
    "type": "stdio",
    "command": "/Users/andrewho/.local/bin/mcp-stitch",
    "args": [],
    "env": {"STITCH_API_KEY": key, "GOOGLE_CLOUD_PROJECT": gcp},
})
claude_path.write_text(json.dumps(claude, indent=2) + "\n")
print(f"updated {claude_path}")

def patch_codex_toml(path: Path):
    text = path.read_text()
    block = (
        "[mcp_servers.stitch.env]\n"
        f'STITCH_API_KEY = "{key}"\n'
        f'GOOGLE_CLOUD_PROJECT = "{gcp}"\n'
    )
    if "[mcp_servers.stitch.env]" in text:
        text = re.sub(
            r"\[mcp_servers\.stitch\.env\][\s\S]*?(?=\n\[mcp_servers\.|\Z)",
            block,
            text,
        )
    else:
        text = text.rstrip() + "\n\n" + block
    path.write_text(text)
    print(f"updated {path}")

patch_codex_toml(Path.home() / ".codex/config.toml")
PY
