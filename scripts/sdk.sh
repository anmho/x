#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck disable=SC1090
source "$ROOT_DIR/scripts/sdk-core.sh"

usage() {
  cat <<'EOF'
Usage:
  scripts/sdk.sh [status|lint|breaking|generate-es|generate-go|generate-server|validate-consumers|publish|publish-all]

Commands:
  status            Show the configured publish targets and local consumer coverage
  lint              Run Buf lint for the omnichannel proto module
  breaking          Run Buf breaking checks against the registry
  generate-es       Generate the ES SDK output from the local proto module
  generate-go       Generate the Go SDK output from the local proto module
  generate-server   Alias for generate-go
  validate-consumers Build in-repo consumers where SDK compatibility can be checked
  publish           Validate, push, resolve, and announce published SDK versions
  publish-all       Alias for publish
EOF
}

MODE="${1:-status}"

case "$MODE" in
  status)
    sdk_status
    ;;
  lint)
    sdk_lint
    ;;
  breaking)
    sdk_breaking
    ;;
  generate-es)
    sdk_generate_es
    ;;
  generate-go)
    sdk_generate_go
    ;;
  generate-server)
    sdk_generate_server
    ;;
  validate-consumers)
    sdk_validate_consumers
    ;;
  publish|publish-all)
    sdk_publish
    ;;
  help|-h|--help)
    usage
    ;;
  *)
    echo "unknown command: $MODE"
    usage
    exit 1
    ;;
esac
