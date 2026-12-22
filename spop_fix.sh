#!/usr/bin/env bash
set -euo pipefail

VERSION="v0.10.7"
SERVICE="go-librespot-daemon.service"
WRAPPER="/bin/start-go-librespot.sh"
SPOP_DIR="/data/plugins/music_service/spop"
DATA_DIR="/data/go-librespot"
TMP_DIR="/tmp/go-librespot-upgrade"

mkdir -p "$TMP_DIR"

echo "[1/6] Stopping $SERVICE..."
sudo systemctl stop "$SERVICE" || true

echo "[2/6] Finding go-librespot binary targets..."
mapfile -t TARGETS < <(
  {
    command -v go-librespot || true
    echo "/usr/bin/go-librespot"
    if [ -f "$WRAPPER" ]; then
      grep -oE '/[A-Za-z0-9_./-]*go-librespot' "$WRAPPER" || true
    fi
  } | awk 'NF && !seen[$0]++'
)

echo "[3/6] Downloading go-librespot $VERSION..."
ARCHIVE=""
for asset in \
  "go-librespot_linux_armv6_rpi.tar.gz" \
  "go-librespot_linux_armv6.tar.gz"
do
  URL="https://github.com/devgianlu/go-librespot/releases/download/${VERSION}/${asset}"
  if curl -fsSL "$URL" -o "$TMP_DIR/$asset"; then
    ARCHIVE="$TMP_DIR/$asset"
    echo "Downloaded $asset"
    break
  fi
done

if [ -z "$ARCHIVE" ]; then
  echo "ERROR: Failed to download $VERSION archive." >&2
  exit 1
fi

tar -zxf "$ARCHIVE" -C "$TMP_DIR"
BIN_SRC="$(find "$TMP_DIR" -maxdepth 2 -type f -name 'go-librespot' | head -n 1)"
if [ -z "$BIN_SRC" ]; then
  echo "ERROR: go-librespot binary not found in archive." >&2
  exit 1
fi

echo "[4/6] Replacing binary targets..."
for target in "${TARGETS[@]}"; do
  if [ -e "$target" ] || [ "$(dirname "$target")" = "/usr/bin" ]; then
    sudo mkdir -p "$(dirname "$target")"
    if [ -f "$target" ] && [ ! -f "${target}.bak.071" ]; then
      sudo cp -p "$target" "${target}.bak.071"
    fi
    sudo install -o volumio -g volumio -m 0755 "$BIN_SRC" "$target"
    echo "Updated $target"
  fi
done

echo "[5/6] Patching spop and config.yml..."
if [ -f "$SPOP_DIR/index.js" ]; then
  [ -f "$SPOP_DIR/index.js.bak" ] || sudo cp -p "$SPOP_DIR/index.js" "$SPOP_DIR/index.js.bak"
  sudo sed -i -E "s/'zeroconf'/'device_auth'/g; s/type: zeroconf/type: device_auth/g" "$SPOP_DIR/index.js"
fi

if [ -f "$SPOP_DIR/config.yml.tmpl" ]; then
  sudo sed -i 's/^log_level: .*/log_level: info/' "$SPOP_DIR/config.yml.tmpl"
fi

sudo rm -f "$DATA_DIR/state.json"

if [ -f "$DATA_DIR/config.yml" ]; then
  sudo sed -i -E '/^credentials:/,$d; s/^log_level: .*/log_level: info/' "$DATA_DIR/config.yml"
  printf "credentials:\n  type: device_auth\n" | sudo tee -a "$DATA_DIR/config.yml" >/dev/null
fi

echo "[6/6] Starting $SERVICE..."
START_TS="$(date '+%Y-%m-%d %H:%M:%S')"
sudo systemctl start "$SERVICE"
sleep 4

echo "--- Version check ---"
for target in "${TARGETS[@]}"; do
  if [ -x "$target" ]; then
    echo "$target: $("$target" --version 2>/dev/null || true)"
  fi
done

echo "--- Journal ---"
journalctl -u "$SERVICE" --since "$START_TS" --no-pager || true
