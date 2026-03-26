# Omnichannel ConnectRPC Proto Module

This directory is the source of truth for the omnichannel ConnectRPC module:

- Module: `buf.build/anmhela/omnichannel`
- Published SDKs: ConnectRPC ES and Go outputs resolved from the registry
- Consumer policy: use published SDKs by default, and keep generated client code out of app repos

## Publish Flow

Validate local changes before publishing:

```bash
./scripts/sdk.sh status
./scripts/sdk.sh lint
./scripts/sdk.sh breaking
./scripts/sdk.sh validate-consumers
```

Publish and announce versions after the checks pass:

```bash
./scripts/sdk.sh publish
```

`publish-all` remains as a compatibility alias for `publish`.

The GitHub workflow `.github/workflows/publish-connectrpc-sdks.yml` runs the same flow automatically on merges to `main` that touch this module, and it still supports `workflow_dispatch` for retries or backfills.

## Local Generation

Use the generation helpers when iterating on unpublished protobuf changes:

```bash
./scripts/sdk.sh generate-es
./scripts/sdk.sh generate-go
./scripts/sdk.sh generate-server
```

## Notes

- `publish` is fail-closed: it validates lint, breaking checks, and in-repo consumer builds before pushing.
- Version output is only announced after `buf push --git-metadata` succeeds and the registry resolves the published SDK versions.
- If you need a temporary local consumer override, prefer a workspace-local path or package alias instead of checking in generated client SDKs.
