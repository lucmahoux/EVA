#!/bin/sh

set -e

REPO="lucmahoux/EVA"
BINARY_NAME="eva"
INSTALL_DIR="/usr/local/bin"
VERSION=${VERSION:-latest}

echo "Installing $BINARY_NAME..."

# ---------------------------------------------------------------------------
# Authenticate via GitHub CLI (required for private repo access)
# ---------------------------------------------------------------------------
if ! command -v gh >/dev/null 2>&1; then
  echo "GitHub CLI (gh) is required but not installed."
  echo "Install it from https://cli.github.com and run 'gh auth login' first."
  exit 1
fi

GH_TOKEN=$(gh auth token 2>/dev/null) || true
if [ -z "$GH_TOKEN" ]; then
  echo "GitHub CLI is not authenticated. Run 'gh auth login' first."
  exit 1
fi

AUTH_HEADER="Authorization: token $GH_TOKEN"

# ---------------------------------------------------------------------------
# Detect OS and Arch
# ---------------------------------------------------------------------------
OS=$(uname | tr '[:upper:]' '[:lower:]')
ARCH=$(uname -m)

case "$ARCH" in
  x86_64) ARCH="amd64" ;;
  arm64|aarch64) ARCH="arm64" ;;
  *) echo "Unsupported architecture: $ARCH"; exit 1 ;;
esac

# ---------------------------------------------------------------------------
# Resolve version
# ---------------------------------------------------------------------------
if [ "$VERSION" = "latest" ]; then
  VERSION=$(curl -sH "$AUTH_HEADER" \
    "https://api.github.com/repos/$REPO/releases/latest" \
    | grep tag_name | cut -d '"' -f4)
  if [ -z "$VERSION" ]; then
    echo "Failed to resolve latest version. Check that you have access to $REPO."
    exit 1
  fi
fi

VERSION_NO_V=$(echo "$VERSION" | sed 's/^v//')
FILENAME="${BINARY_NAME}_${VERSION_NO_V}_${OS}_${ARCH}.tar.gz"

echo "Downloading $BINARY_NAME $VERSION ($OS/$ARCH)..."

# ---------------------------------------------------------------------------
# Download release asset via GitHub API (works for private repos)
# ---------------------------------------------------------------------------
# We must use the asset API URL (not browser_download_url) because private
# repo redirects strip the Authorization header.
ASSET_ID=$(curl -sH "$AUTH_HEADER" \
  "https://api.github.com/repos/$REPO/releases/tags/$VERSION" \
  | grep -B 3 "\"name\": *\"${FILENAME}\"" \
  | grep '"id":' | head -1 | grep -o '[0-9]\+')

if [ -z "$ASSET_ID" ]; then
  echo "Asset '$FILENAME' not found in release $VERSION."
  echo "Check that the release exists and the asset is available."
  exit 1
fi

HTTP_STATUS=$(curl -sL \
  -H "$AUTH_HEADER" \
  -H "Accept: application/octet-stream" \
  -o /tmp/"$FILENAME" -w "%{http_code}" \
  "https://api.github.com/repos/$REPO/releases/assets/$ASSET_ID")

if [ "$HTTP_STATUS" != "200" ]; then
  echo "Failed to download binary (HTTP $HTTP_STATUS)."
  rm -f /tmp/"$FILENAME"
  exit 1
fi

tar -xzf /tmp/"$FILENAME" -C /tmp
rm -f /tmp/"$FILENAME"

# ---------------------------------------------------------------------------
# Install binary
# ---------------------------------------------------------------------------
echo "Moving binary to $INSTALL_DIR..."
sudo mv "/tmp/$BINARY_NAME" "$INSTALL_DIR/$BINARY_NAME"
chmod +x "$INSTALL_DIR/$BINARY_NAME"

# ---------------------------------------------------------------------------
# Set up config
# ---------------------------------------------------------------------------
EVA_DIR="$HOME/.eva"
mkdir -p "$EVA_DIR"

if [ -f "/tmp/config.example.yaml" ]; then
  mv "/tmp/config.example.yaml" "$EVA_DIR/config.example.yaml"
fi

# Reuse the gh token for EVA's own GitHub config
GH_PAT="$GH_TOKEN"

if [ -z "$GH_PAT" ]; then
  echo "No token available. Skipping config setup -- edit $EVA_DIR/config.yaml manually."
else
  WRITE_CONFIG=true
  if [ -f "$EVA_DIR/config.yaml" ]; then
    printf "$EVA_DIR/config.yaml already exists. Overwrite? [y/N]: "
    read -r CONFIRM < /dev/tty
    case "$CONFIRM" in
      y|Y) WRITE_CONFIG=true ;;
      *)   WRITE_CONFIG=false; echo "Existing config left untouched." ;;
    esac
  fi

  if [ "$WRITE_CONFIG" = "true" ]; then
    sed "s|github_token: \"ghp_xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx\"|github_token: \"$GH_PAT\"|" \
      "$EVA_DIR/config.example.yaml" > "$EVA_DIR/config.yaml"
    echo "Config written to $EVA_DIR/config.yaml"
  fi
fi

echo "Installed $BINARY_NAME $VERSION to $INSTALL_DIR"
