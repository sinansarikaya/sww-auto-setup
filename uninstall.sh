#!/usr/bin/env bash
set -e

# Stop and disable services

systemctl --user disable --now change_wallpaper.timer change_wallpaper.service swww.service || true

# Remove service files and config

rm -f "$HOME/.config/systemd/user/change_wallpaper.timer" \
      "$HOME/.config/systemd/user/change_wallpaper.service" \
      "$HOME/.config/systemd/user/swww.service" || true
rm -rf "$HOME/.config/swww" || true

echo "Swww wallpaper setup uninstalled successfully."