#!/usr/bin/env bash

set -e

CONFIG_DIR="$HOME/.config/swww"
SYSTEMD_DIR="$HOME/.config/systemd/user"

mkdir -p "$CONFIG_DIR"
mkdir -p "$SYSTEMD_DIR"

# Ask for wallpaper change interval

read -p "Choose wallpaper change interval (10m/30m/1h/1d) [default=1h]: " INTERVAL
INTERVAL=${INTERVAL:-1h}

# Ask for transition effect (accept broader swww transitions)

read -p "Choose transition effect (simple/any/random/center/outer/left/right/top/bottom/fade) [default=any]: " EFFECT
EFFECT=${EFFECT:-any}

# Ask for wallpapers directory (best practice: ~/Pictures/Wallpapers)
read -p "Wallpapers directory [default=$HOME/Pictures/Wallpapers]: " WALLPAPERS_DIR_INPUT
WALLPAPERS_DIR_INPUT=${WALLPAPERS_DIR_INPUT:-"$HOME/Pictures/Wallpapers"}
mkdir -p "$WALLPAPERS_DIR_INPUT"

# Ask for per-output mode (multi-monitor different images)
read -p "Enable per-output wallpapers? (y/N): " PER_OUTPUT_ANSWER
case "$PER_OUTPUT_ANSWER" in
  y|Y) PER_OUTPUT_VAL=1 ;;
  *)   PER_OUTPUT_VAL=0 ;;
esac

# Ask to copy demo wallpapers from repo
read -p "Use demo wallpapers from this repo? (y/N): " DEMO_ANSWER
REPO_DIR="$(cd "$(dirname "$0")" && pwd)"
if [ "$DEMO_ANSWER" = "y" ] || [ "$DEMO_ANSWER" = "Y" ]; then
  if [ -d "$REPO_DIR/Wallpapers" ]; then
    mkdir -p "$WALLPAPERS_DIR_INPUT"
    # Copy without overwriting existing files
    cp -r -n "$REPO_DIR/Wallpapers/"* "$WALLPAPERS_DIR_INPUT" 2>/dev/null || true
  fi
fi

# Create wallpaper change script

cat > "$CONFIG_DIR/swww.sh" <<'EOF'
#!/usr/bin/env bash
set -e

# Available transitions:
# simple, any, random, center, outer, left, right, top, bottom
# You may also set SWWW_TRANSITION_FPS and SWWW_TRANSITION_STEP env vars.
# Example: export SWWW_TRANSITION_FPS=60; export SWWW_TRANSITION_STEP=120

EFFECT="__EFFECT__"
WALLPAPERS_DIR="__WALLPAPERS_DIR__"

CACHE_DIR="$HOME/.cache/swww-auto-setup"
LAST_FILE="$CACHE_DIR/last_wallpaper"
mkdir -p "$CACHE_DIR"

# Optional: set to 1 to use per-output wallpapers (multi-monitor distinct images)
# Toggle by editing this script after install: set PER_OUTPUT=1 to enable
PER_OUTPUT=__PER_OUTPUT__

if [ ! -d "$WALLPAPERS_DIR" ]; then
  echo "Wallpapers directory not found: $WALLPAPERS_DIR" >&2
  exit 1
fi

# Ensure swww daemon is running in the session
if ! command -v swww >/dev/null 2>&1; then
  echo "swww is not installed." >&2
  exit 1
fi

if ! swww query >/dev/null 2>&1; then
  (swww-daemon -f xrgb >/dev/null 2>&1 &)
  sleep 0.2
fi

# Discover images (supported by swww: avif, jpeg, png, gif, pnm, tga, tiff, webp, bmp, farbfeld, svg)
# Note: avif requires swww built with --features=avif; svg must be static.
ALL_FILES=$(find "$WALLPAPERS_DIR" -type f \
  \( -iname "*.png" \
   -o -iname "*.jpg" -o -iname "*.jpeg" \
   -o -iname "*.webp" \
   -o -iname "*.avif" \
   -o -iname "*.gif" \
   -o -iname "*.pnm" -o -iname "*.ppm" -o -iname "*.pgm" \
   -o -iname "*.tga" \
   -o -iname "*.tiff" -o -iname "*.tif" \
   -o -iname "*.bmp" \
   -o -iname "*.ff" \
   -o -iname "*.svg" \))

if [ -z "$ALL_FILES" ]; then
  echo "No wallpapers found in $WALLPAPERS_DIR" >&2
  exit 1
fi

if [ -f "$LAST_FILE" ]; then
  LAST=$(cat "$LAST_FILE" 2>/dev/null || true)
else
  LAST=""
fi

pick_non_repeating() {
  local last_ref="$1"
  local all_list="$2"
  local used_list="$3" # newline-separated
  local last_val=""
  if [ -f "$last_ref" ]; then
    last_val=$(cat "$last_ref" 2>/dev/null || true)
  fi
  local candidates
  candidates="$all_list"
  if [ -n "$last_val" ]; then
    candidates=$(echo "$candidates" | grep -vxF "$last_val" || true)
  fi
  # Exclude already used in this run
  if [ -n "$used_list" ]; then
    while IFS= read -r used; do
      [ -n "$used" ] && candidates=$(echo "$candidates" | grep -vxF "$used" || true)
    done <<< "$used_list"
  fi
  if [ -z "$candidates" ]; then
    candidates="$all_list"
  fi
  echo "$candidates" | shuf -n 1
}

if [ "$PER_OUTPUT" -eq 1 ]; then
  # Per-output selection: set different image per monitor
  # Detect outputs from swww query using multiple strategies
  detect_outputs() {
    # Strategy 1: quoted names
    swww query 2>/dev/null | awk -F '"' '/^Output /{print $2}'
    # Strategy 2: unquoted names (second field), strip trailing colon/quotes
    swww query 2>/dev/null | awk '/^Output /{print $2}' | sed 's/[":]//g'
    # Strategy 3: Hyprland fallback via hyprctl (text mode)
    if command -v hyprctl >/dev/null 2>&1; then
      hyprctl monitors 2>/dev/null | awk '/^Monitor /{print $2}' | sed 's/://'
    fi
  }
  mapfile -t outputs < <(detect_outputs | sed '/^$/d' | sort -u)
  if [ ${#outputs[@]} -eq 0 ]; then
    # Fallback: set one image globally if we can't detect outputs
    WALLPAPER=$(pick_non_repeating "$LAST_FILE" "$ALL_FILES" "")
    swww img "$WALLPAPER" --transition-type "$EFFECT"
    echo "$WALLPAPER" > "$LAST_FILE"
  else
    used_this_run=""
    for out in "${outputs[@]}"; do
      # Keep a last file per output
      safe_out=$(echo "$out" | tr '/ ' '__')
      per_last="$CACHE_DIR/last_${safe_out}"
      WALLPAPER=$(pick_non_repeating "$per_last" "$ALL_FILES" "$used_this_run")
      swww img -o "$out" "$WALLPAPER" --transition-type "$EFFECT"
      echo "$WALLPAPER" > "$per_last"
      used_this_run=$(printf "%s\n%s" "$used_this_run" "$WALLPAPER" | sed '/^$/d')
    done
    # Update global last as the last one we set (optional)
    echo "$WALLPAPER" > "$LAST_FILE"
  fi
else
  # Single selection for all outputs
  WALLPAPER=$(pick_non_repeating "$LAST_FILE" "$ALL_FILES" "")
  swww img "$WALLPAPER" --transition-type "$EFFECT"
  echo "$WALLPAPER" > "$LAST_FILE"
fi
EOF
sed -i "s|__EFFECT__|$EFFECT|" "$CONFIG_DIR/swww.sh"
sed -i "s|__WALLPAPERS_DIR__|$WALLPAPERS_DIR_INPUT|" "$CONFIG_DIR/swww.sh"
sed -i "s|__PER_OUTPUT__|$PER_OUTPUT_VAL|" "$CONFIG_DIR/swww.sh"
chmod +x "$CONFIG_DIR/swww.sh"

# Create swww.service

cat > "$SYSTEMD_DIR/swww.service" <<EOF
[Unit]
Description=Start swww daemon
PartOf=graphical-session.target
After=graphical-session.target

[Service]
ExecStart=/usr/bin/swww-daemon -f xrgb
Restart=on-failure

[Install]
WantedBy=graphical-session.target
EOF

# Create change_wallpaper.service

cat > "$SYSTEMD_DIR/change_wallpaper.service" <<EOF
[Unit]
Description=Change wallpaper using swww
Requires=swww.service
After=swww.service

[Service]
Type=oneshot
ExecStart=/bin/bash %h/.config/swww/swww.sh

[Install]
WantedBy=default.target
EOF

# Create change_wallpaper.timer

cat > "$SYSTEMD_DIR/change_wallpaper.timer" <<EOF
[Unit]
Description=Timer to change wallpapers

[Timer]
OnBootSec=1m
OnUnitActiveSec=$INTERVAL
Persistent=true
Unit=change_wallpaper.service
AccuracySec=1s
# Examples for intervals:
# OnUnitActiveSec=30s  # every 30 seconds
# OnUnitActiveSec=5m   # every 5 minutes
# OnUnitActiveSec=2h   # every 2 hours
# OnUnitActiveSec=1d   # every 1 day

[Install]
WantedBy=timers.target
EOF

# Inform user

echo "Installation complete!"
echo "Applying systemd user changes..."
systemctl --user daemon-reload || true
systemctl --user enable --now swww.service || true
systemctl --user enable --now change_wallpaper.timer || true
# Do an immediate first run
systemctl --user start change_wallpaper.service || true
echo "Wallpapers directory in use: $WALLPAPERS_DIR_INPUT"
echo "Tip: If it doesn't start after login, ensure you're using systemd user session and Wayland is running."
echo "To run services even without logging in (not recommended for Wayland apps), you can enable lingering: 'loginctl enable-linger "$USER"'"
echo "You can uninstall anytime by running the uninstall.sh script in this repo or removing the units in ~/.config/systemd/user."
echo "Enjoy your dynamic wallpapers!"