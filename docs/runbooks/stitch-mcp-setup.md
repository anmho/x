# Stitch MCP Setup

[Google Stitch](https://stitch.withgoogle.com/) provides AI-powered UI design via MCP. Configure it for Cursor, Claude Code, and Codex using a shared Vault-backed wrapper (same pattern as Grafana).

**Prerequisite:** API key stored in Vault at `secret/prod/providers/google/stitch`, field `stitch.api_key`. Get or rotate the key from [Stitch settings](https://stitch.withgoogle.com/settings).

Official docs: [Stitch via MCP](https://stitch.withgoogle.com/docs/mcp/setup)

If MCP startup fails with Vault errors, run `vault login` (or export `VAULT_TOKEN`) in the environment that launches the harness, then restart the client.

Unlike Greptile, you do **not** need `STITCH_API_KEY` in your shell — the wrapper reads Vault at process start.

---

## Shared wrapper

All harnesses call:

```text
~/.local/bin/mcp-stitch
```

Which:

1. Reads `stitch.api_key` from `secret/prod/providers/google/stitch`
2. Runs `@_davideast/stitch-mcp proxy` (stdio bridge to `https://stitch.googleapis.com/mcp`)

---

## Cursor

Configured in `~/.cursor/mcp.json`:

```json
"stitch": {
  "command": "/Users/andrewho/.local/bin/mcp-stitch",
  "args": []
}
```

Restart Cursor or reload MCP (Settings → Tools & MCP).

---

## Claude Code (CLI)

Configured in `~/.claude.json` global `mcpServers`:

```json
"stitch": {
  "type": "stdio",
  "command": "/Users/andrewho/.local/bin/mcp-stitch",
  "args": []
}
```

Restart Claude Code after changes.

---

## Codex (CLI)

Configured in `~/.codex/config.toml`:

```toml
[mcp_servers.stitch]
command = "/Users/andrewho/.local/bin/mcp-stitch"
startup_timeout_sec = 30.0
tool_timeout_sec = 120.0
```

Restart Codex after changes.

---

## Project X (monorepo)

Checked-in configs for agents started from `repos/projects/x`:

| Harness | File |
|---------|------|
| Claude Code (project) | `x/.mcp.json` |
| Codex (project) | `x/.codex/config.toml` |
| agent-runner worker | `x/apps/agent-runner/mcp-config.json` |

All use the same `mcp-stitch` wrapper as global harnesses. Run `vault login` before starting the worker or Codex from a clean shell.

**agent-runner note:** The worker loads these MCP servers but only allows `mcp__tools__*` tools by default. To invoke Stitch from agent-runner, extend `MCP_ALLOWED_TOOLS` in `apps/agent-runner/src/claude.ts`.

---

## Symphony

Symphony drives **Codex app-server** (`codex app-server --listen stdio://`). It inherits MCP from the user-level `~/.codex/config.toml` (including `stitch`). No separate Symphony MCP file is required.

---

## Cursor Cloud Agents

Cloud agents cannot run the Vault-backed local wrapper. Add a dashboard secret instead:

| Key | Source |
|-----|--------|
| `STITCH_API_KEY` | [Stitch settings](https://stitch.withgoogle.com/settings) or Vault field `stitch.api_key` |

In [cursor.com/agents](https://cursor.com/agents) → MCP, add **stdio** is not supported in cloud; use the remote Stitch MCP URL from [Stitch MCP setup](https://stitch.withgoogle.com/docs/mcp/setup) with bearer auth bound to `STITCH_API_KEY`, **or** rely on local Cursor only for Stitch.

See [cursor-cloud-parity.md](./cursor-cloud-parity.md) for the full cloud MCP list.

---

## Sync key into local harness configs (optional)

Cursor often launches MCP without Vault in PATH. Copy the key from Vault into **home-directory** configs only:

```bash
/Users/andrewho/repos/projects/x/scripts/sync-stitch-mcp-from-vault.sh
```

Updates `~/.cursor/mcp.json`, `~/.claude.json`, and `~/.codex/config.toml` with `STITCH_API_KEY` in the `stitch` server `env`. Git-tracked `x/.mcp.json` and `x/.codex/config.toml` keep `mcp-stitch` (Vault at runtime) so secrets are not committed.

---

## Verify

```bash
export VAULT_ADDR="${VAULT_ADDR:-https://vault.anmho.com}"
vault kv get -mount=secret prod/providers/google/stitch

STITCH_API_KEY="$(vault kv get -mount=secret -field=stitch.api_key prod/providers/google/stitch)" \
  GOOGLE_CLOUD_PROJECT=anmho-infra-prod \
  npx -y @_davideast/stitch-mcp doctor
```

Expected: `All checks passed!`

Optional harness checks:

```bash
claude mcp list    # stitch should appear
```

---

## Rotate key

```bash
vault kv put -mount=secret prod/providers/google/stitch \
  stitch.api_key="YOUR_NEW_KEY_FROM_STITCH_SETTINGS"
```

Restart MCP clients (Cursor, Claude, Codex).

---

## Project files

| File | Purpose |
|------|---------|
| `~/.local/bin/mcp-stitch` | Vault fetch + stitch-mcp proxy |
| `~/.cursor/mcp.json` | Cursor IDE global MCP |
| `~/.claude.json` | Claude Code global MCP |
| `~/.codex/config.toml` | Codex CLI global MCP |
| `x/.mcp.json` | Claude Code project MCP (x monorepo) |
| `x/.codex/config.toml` | Codex project MCP (x monorepo) |
| `x/apps/agent-runner/mcp-config.json` | Project X agent-runner worker |

**Note:** Do not use the remote HTTP `url` config for Stitch in Cursor — use the stdio wrapper instead (known Cursor OAuth/URL protocol issues).
