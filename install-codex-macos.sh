#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<'EOF'
Usage:
  ./install-codex-macos.sh \
    --azure-base-url "https://<resource>.cognitiveservices.azure.com/openai/v1" \
    --azure-model "gpt-5.4" \
    --azure-api-key "<your-key>"

  AZURE_BASE_URL="https://<resource>.cognitiveservices.azure.com/openai/v1" \
  AZURE_MODEL="gpt-5.4" \
  AZURE_API_KEY="<your-key>" \
  ./install-codex-macos.sh

Optional environment variables:
  CODEX_PROVIDER_NAME   Default: azure-gpt54
  CODEX_CLI_VERSION     Default: latest
  INSTALL_CODEX_APP     Default: true

Optional command line flags:
  --azure-base-url
  --azure-model
  --azure-api-key
  --codex-provider-name
  --codex-cli-version
  --install-codex-app
EOF
}

require_var() {
  local name="$1"
  if [[ -z "${!name:-}" ]]; then
    echo "Missing required variable: $name" >&2
    usage
    exit 1
  fi
}

update_managed_block() {
  local file="$1"
  local begin="# >>> codex-azure managed >>>"
  local end="# <<< codex-azure managed <<<"
  local tmp

  mkdir -p "$(dirname "$file")"
  touch "$file"
  tmp="$(mktemp)"

  awk -v begin="$begin" -v end="$end" '
    $0 == begin { skip=1; next }
    $0 == end { skip=0; next }
    skip != 1 { print }
  ' "$file" > "$tmp"

  {
    cat "$tmp"
    printf '\n%s\n' "$begin"
    printf 'export AZURE_API_KEY=%q\n' "$AZURE_API_KEY"
    printf '%s\n' "$end"
  } > "$file"

  rm -f "$tmp"
}

require_arg_value() {
  local flag="$1"
  local value="${2-}"

  if [[ -z "$value" || "$value" == --* ]]; then
    echo "Missing value for $flag" >&2
    usage
    exit 1
  fi
}

parse_args() {
  while [[ $# -gt 0 ]]; do
    case "$1" in
      -h|--help)
        usage
        exit 0
        ;;
      --azure-base-url)
        require_arg_value "$1" "${2-}"
        AZURE_BASE_URL="$2"
        shift 2
        ;;
      --azure-base-url=*)
        AZURE_BASE_URL="${1#*=}"
        shift
        ;;
      --azure-model)
        require_arg_value "$1" "${2-}"
        AZURE_MODEL="$2"
        shift 2
        ;;
      --azure-model=*)
        AZURE_MODEL="${1#*=}"
        shift
        ;;
      --azure-api-key)
        require_arg_value "$1" "${2-}"
        AZURE_API_KEY="$2"
        shift 2
        ;;
      --azure-api-key=*)
        AZURE_API_KEY="${1#*=}"
        shift
        ;;
      --codex-provider-name)
        require_arg_value "$1" "${2-}"
        CODEX_PROVIDER_NAME="$2"
        shift 2
        ;;
      --codex-provider-name=*)
        CODEX_PROVIDER_NAME="${1#*=}"
        shift
        ;;
      --codex-cli-version)
        require_arg_value "$1" "${2-}"
        CODEX_CLI_VERSION="$2"
        shift 2
        ;;
      --codex-cli-version=*)
        CODEX_CLI_VERSION="${1#*=}"
        shift
        ;;
      --install-codex-app)
        require_arg_value "$1" "${2-}"
        INSTALL_CODEX_APP="$2"
        shift 2
        ;;
      --install-codex-app=*)
        INSTALL_CODEX_APP="${1#*=}"
        shift
        ;;
      *)
        echo "Unknown argument: $1" >&2
        usage
        exit 1
        ;;
    esac
  done
}

if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "This script only supports macOS." >&2
  exit 1
fi

AZURE_BASE_URL="${AZURE_BASE_URL:-}"
AZURE_MODEL="${AZURE_MODEL:-}"
AZURE_API_KEY="${AZURE_API_KEY:-}"
CODEX_PROVIDER_NAME="${CODEX_PROVIDER_NAME:-azure-gpt54}"
CODEX_CLI_VERSION="${CODEX_CLI_VERSION:-latest}"
INSTALL_CODEX_APP="${INSTALL_CODEX_APP:-true}"

parse_args "$@"

require_var AZURE_BASE_URL
require_var AZURE_MODEL
require_var AZURE_API_KEY

if ! command -v npm >/dev/null 2>&1; then
  if command -v brew >/dev/null 2>&1; then
    echo "npm not found. Installing Node.js via Homebrew..."
    brew install node
  else
    echo "npm is required. Install Node.js or Homebrew first." >&2
    exit 1
  fi
fi

echo "Installing Codex CLI..."
if [[ "$CODEX_CLI_VERSION" == "latest" ]]; then
  npm install -g @openai/codex
else
  npm install -g "@openai/codex@$CODEX_CLI_VERSION"
fi

CONFIG_DIR="$HOME/.codex"
CONFIG_FILE="$CONFIG_DIR/config.toml"
mkdir -p "$CONFIG_DIR"
chmod 700 "$CONFIG_DIR"

cat > "$CONFIG_FILE" <<EOF
model = "$AZURE_MODEL"
model_provider = "$CODEX_PROVIDER_NAME"
model_reasoning_effort = "medium"

[model_providers.$CODEX_PROVIDER_NAME]
name = "Azure Foundry"
base_url = "$AZURE_BASE_URL"
env_key = "AZURE_API_KEY"
wire_api = "responses"

[profiles.default]
model = "$AZURE_MODEL"
model_provider = "$CODEX_PROVIDER_NAME"
model_reasoning_effort = "medium"

[features]
multi_agent = true
EOF

chmod 600 "$CONFIG_FILE"

echo "Persisting AZURE_API_KEY for shell sessions..."
update_managed_block "$HOME/.zprofile"
update_managed_block "$HOME/.bash_profile"

echo "Setting AZURE_API_KEY for the current user login session..."
launchctl setenv AZURE_API_KEY "$AZURE_API_KEY"

PLIST_DIR="$HOME/Library/LaunchAgents"
PLIST_FILE="$PLIST_DIR/com.openai.codex.azure-env.plist"
mkdir -p "$PLIST_DIR"

cat > "$PLIST_FILE" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>
  <string>com.openai.codex.azure-env</string>
  <key>ProgramArguments</key>
  <array>
    <string>/bin/launchctl</string>
    <string>setenv</string>
    <string>AZURE_API_KEY</string>
    <string>$AZURE_API_KEY</string>
  </array>
  <key>RunAtLoad</key>
  <true/>
</dict>
</plist>
EOF

launchctl bootout "gui/$(id -u)" "$PLIST_FILE" >/dev/null 2>&1 || true
launchctl bootstrap "gui/$(id -u)" "$PLIST_FILE"
launchctl kickstart -k "gui/$(id -u)/com.openai.codex.azure-env" >/dev/null 2>&1 || true

if [[ "$INSTALL_CODEX_APP" == "true" ]]; then
  if [[ -d "/Applications/Codex.app" ]]; then
    echo "Codex.app already exists at /Applications/Codex.app"
  else
    echo "Launching Codex app installer..."
    codex app >/dev/null 2>&1 &
    sleep 5
  fi
fi

echo
echo "macOS deployment finished."
echo "Config file: $CONFIG_FILE"
echo "Provider:    $CODEX_PROVIDER_NAME"
echo "Model:       $AZURE_MODEL"
echo
echo "Validation commands:"
echo "  codex --version"
echo "  codex -p default"
