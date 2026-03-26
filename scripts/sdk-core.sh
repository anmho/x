#!/usr/bin/env bash

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

BUF_BIN="${BUF_BIN:-buf}"
BUF_TOKEN_ENV="${BUF_TOKEN_ENV:-BUF_TOKEN}"

OMNICHANNEL_PROTO_DIR="${OMNICHANNEL_PROTO_DIR:-$ROOT_DIR/services/omnichannel/backend/proto}"
OMNICHANNEL_MODULE_REF="${OMNICHANNEL_MODULE_REF:-buf.build/anmhela/omnichannel}"
OMNICHANNEL_ES_PLUGIN_REF="${OMNICHANNEL_ES_PLUGIN_REF:-buf.build/bufbuild/es}"
OMNICHANNEL_GO_PLUGIN_REF="${OMNICHANNEL_GO_PLUGIN_REF:-buf.build/protocolbuffers/go}"

SDK_CONSUMER_BUILD_DIRS=(
  "apps/cloud-console"
)

run() {
  echo "==> $*"
  "$@"
}

require_buf() {
  if ! command -v "$BUF_BIN" >/dev/null 2>&1; then
    echo "buf not found on PATH"
    echo "hint: install Buf CLI or run this through the publish workflow"
    exit 1
  fi
}

require_dir() {
  local path="$1"
  local label="$2"

  if [[ ! -d "$path" ]]; then
    echo "$label not found: $path"
    echo "hint: check out the proto module before running SDK publish or generation commands"
    exit 1
  fi
}

require_buf_token() {
  local token_name="$BUF_TOKEN_ENV"

  if [[ -z "${!token_name:-}" ]]; then
    echo "$token_name is required for publish/version resolution"
    echo "hint: export $token_name or configure the GitHub Actions secret"
    exit 1
  fi
}

module_name() {
  basename "$OMNICHANNEL_PROTO_DIR"
}

buf_module_cmd() {
  local module_dir="$1"
  shift

  require_buf
  require_dir "$module_dir" "proto module"
  (
    cd "$module_dir"
    run "$BUF_BIN" "$@"
  )
}

sdk_status() {
  echo "Configured ConnectRPC publish targets:"
  echo "- omnichannel module: $OMNICHANNEL_MODULE_REF"
  echo "- proto directory: $OMNICHANNEL_PROTO_DIR"
  echo "- ES plugin: $OMNICHANNEL_ES_PLUGIN_REF"
  echo "- Go plugin: $OMNICHANNEL_GO_PLUGIN_REF"

  if [[ -d "$OMNICHANNEL_PROTO_DIR" ]]; then
    echo "- proto module: present"
  else
    echo "- proto module: missing"
  fi

  echo "Consumer validation targets:"
  local consumer
  for consumer in "${SDK_CONSUMER_BUILD_DIRS[@]}"; do
    if [[ -f "$ROOT_DIR/$consumer/package.json" ]]; then
      echo "- $consumer: present"
    else
      echo "- $consumer: missing"
    fi
  done
}

sdk_lint() {
  buf_module_cmd "$OMNICHANNEL_PROTO_DIR" lint
}

sdk_breaking() {
  buf_module_cmd "$OMNICHANNEL_PROTO_DIR" breaking --against-registry
}

sdk_generate_es() {
  buf_module_cmd "$OMNICHANNEL_PROTO_DIR" generate --template buf.gen.client.yaml
}

sdk_generate_go() {
  buf_module_cmd "$OMNICHANNEL_PROTO_DIR" generate --template buf.gen.server.yaml
}

sdk_generate_server() {
  sdk_generate_go
}

sdk_validate_consumers() {
  local consumer
  local ran=0

  for consumer in "${SDK_CONSUMER_BUILD_DIRS[@]}"; do
    if [[ ! -f "$ROOT_DIR/$consumer/package.json" ]]; then
      echo "skip: $consumer (package.json not found)"
      continue
    fi

    ran=1
    run npm --prefix "$ROOT_DIR/$consumer" run build
  done

  if [[ "$ran" -eq 0 ]]; then
    echo "no in-repo consumer builds were available"
  fi
}

resolve_sdk_version() {
  local plugin_ref="$1"

  require_buf
  require_buf_token

  (
    cd "$OMNICHANNEL_PROTO_DIR"
    "$BUF_BIN" registry sdk version --module="$OMNICHANNEL_MODULE_REF" --plugin="$plugin_ref"
  )
}

sdk_publish() {
  require_dir "$OMNICHANNEL_PROTO_DIR" "proto module"
  require_buf
  require_buf_token

  sdk_lint
  sdk_breaking
  sdk_validate_consumers

  (
    cd "$OMNICHANNEL_PROTO_DIR"
    run "$BUF_BIN" push --git-metadata
  )

  local es_version
  local go_version
  es_version="$(resolve_sdk_version "$OMNICHANNEL_ES_PLUGIN_REF")"
  go_version="$(resolve_sdk_version "$OMNICHANNEL_GO_PLUGIN_REF")"

  echo "published ConnectRPC SDKs:"
  echo "- $OMNICHANNEL_MODULE_REF ($OMNICHANNEL_ES_PLUGIN_REF) -> $es_version"
  echo "- $OMNICHANNEL_MODULE_REF ($OMNICHANNEL_GO_PLUGIN_REF) -> $go_version"

  if [[ -n "${GITHUB_STEP_SUMMARY:-}" ]]; then
    {
      echo "### Published ConnectRPC SDKs"
      echo ""
      echo "- Module: \`$OMNICHANNEL_MODULE_REF\`"
      echo "- \`$OMNICHANNEL_ES_PLUGIN_REF\` -> \`$es_version\`"
      echo "- \`$OMNICHANNEL_GO_PLUGIN_REF\` -> \`$go_version\`"
    } >> "$GITHUB_STEP_SUMMARY"
  fi
}
