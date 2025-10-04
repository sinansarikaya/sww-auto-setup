# Swww Wallpaper Auto Setup

Easily set up and manage automatic wallpaper changes with **swww** on Linux using **systemd user services**.

---

## Table of Contents

- [Features](#features)
- [Prerequisites](#prerequisites)
- [Installation](#installation)
- [Configuration](#configuration)
  - [Change Wallpaper Interval](#change-wallpaper-interval)
  - [Change Transition Effect](#change-transition-effect)
  - [Per-Output Mode (Multi-Monitor)](#per-output-mode-multi-monitor)
  - [Transition Effects & Options](#transition-effects--options)
- [Usage](#usage)
  - [Manual Wallpaper Change](#manual-wallpaper-change)
- [Troubleshooting](#troubleshooting)
- [Uninstall](#uninstall)

---

## Features

- 🖥️ **Multi-compositor support:** Hyprland, Sway, KDE Plasma (Wayland), GNOME (Wayland), and X11 (feh/nitrogen)
- 🔧 **Automatic installation:** Builds swww from source if not available in repos
- ✨ Automatically starts `swww-daemon` on Wayland compositor startup (when supported)
- 🔄 Automatic wallpaper rotation at configurable intervals
- 🎲 Random wallpaper selection from your directory
- 🎨 Smooth transition effects with customizable options (compositor-dependent)
- 🖥️ Optional per-monitor wallpaper support
- 🚫 Smart non-repeating selection (no consecutive duplicates)
- 📁 Support for multiple image formats: `png`, `jpg`, `jpeg`, `webp`, `avif`, `gif`, `pnm` (`ppm`/`pgm`), `tga`, `tiff`/`tif`, `bmp`, `farbfeld` (`ff`), `svg` (static only)

**Note:** `avif` requires swww built with `--features=avif`. SVG animations are not supported.

---

## Prerequisites

### Automatic Installation

The installer will automatically:
- Detect your desktop environment/compositor
- Skip `swww` installation on GNOME (uses `gsettings` instead)
- Detect if `swww` is available in your distribution's repositories
- If not available, build it from source (requires Rust/Cargo)
- Install all necessary build dependencies

**Note:** On GNOME, `swww` is not installed as GNOME uses its native `gsettings` API for wallpaper management. This saves disk space and installation time.

### Manual Installation (Optional)

If you prefer to install `swww` manually before running the installer:

#### Installation by Distribution:

<details>
<summary><b>Arch Linux / Arch-based systems</b></summary>

```bash
paru -S swww
# or
yay -S swww
```
</details>

<details>
<summary><b>Debian / Ubuntu-based systems</b></summary>

```bash
sudo apt install swww
```
</details>

<details>
<summary><b>Fedora / Red Hat-based systems</b></summary>

```bash
sudo dnf install swww
```
</details>

<details>
<summary><b>Build from source</b></summary>

```bash
git clone https://github.com/LGFae/swww
cd swww
cargo build --release
sudo cp target/release/swww* /usr/local/bin/
```

More info: [https://github.com/LGFae/swww](https://github.com/LGFae/swww)
</details>

### Compositor Support

The script automatically detects your environment and uses the appropriate backend:

| Environment | Backend | Transition Effects |
|-------------|---------|-------------------|
| **Hyprland** (Wayland) | swww | ✅ Full support |
| **Sway** (Wayland) | swww | ✅ Full support |
| **KDE Plasma** (Wayland) | swww / plasma-apply-wallpaperimage | ✅ Full support |
| **GNOME** (Wayland) | gsettings | ❌ No transitions* |
| **X11** (any DE) | feh / nitrogen | ❌ No transitions |

**\*GNOME Limitation:** GNOME's `gsettings` API does not support transition effects. Wallpapers will change instantly without animations. This is a GNOME compositor limitation, not a script limitation.

---

## Installation

1. **Clone this repository:**
   ```bash
   git clone https://github.com/sinansarikaya/swww-auto-setup.git
   cd swww-auto-setup
   ```

2. **Make scripts executable:**
   ```bash
   chmod +x install.sh uninstall.sh
   ```

3. **Run the installer:**
   ```bash
   ./install.sh
   ```

### Installation Prompts

During installation, you'll be asked to configure:

| Option | Choices | Default | Availability |
|--------|---------|---------|--------------|
| **Wallpaper change interval** | `10m` / `30m` / `1h` / `1d` | `1h` | All systems |
| **Transition effect** | `simple` / `any` / `random` / `center` / `outer` / `left` / `right` / `top` / `bottom` | `any` | Wayland (except GNOME) |
| **Wallpapers directory** | Any path | `~/Pictures/Wallpapers` | All systems |
| **Per-output mode** (different wallpaper per monitor) | `y` / `N` | `N` | Wayland (except GNOME) |
| **Use demo wallpapers** | `y` / `N` | - | All systems |

**Note:** On GNOME and X11 systems, transition effect and per-output options are not available as these environments don't support animated wallpaper transitions.

**Best Practice:** Store wallpapers in a subdirectory of your home directory (e.g., `~/Pictures/Wallpapers`).

The installer will:
- Create systemd user units
- Enable the wallpaper change timer
- Trigger an immediate first wallpaper change

---

## Configuration

### Change Wallpaper Interval

Edit the timer unit file:
```bash
nano ~/.config/systemd/user/change_wallpaper.timer
```

Modify the `OnUnitActiveSec=` value:

```ini
OnUnitActiveSec=30s  # Every 30 seconds
OnUnitActiveSec=5m   # Every 5 minutes
OnUnitActiveSec=2h   # Every 2 hours
OnUnitActiveSec=1d   # Every day
```

**Apply changes:**
```bash
systemctl --user daemon-reload
systemctl --user restart change_wallpaper.timer
```

---

### Change Transition Effect

**Note:** This only applies to systems that support transitions (Hyprland, Sway, KDE Plasma). GNOME and X11 do not support transition effects.

Edit the script:
```bash
nano ~/.config/swww/swww.sh
```

Find and modify the line:
```bash
EFFECT="any"
```

**Available transitions:** `simple`, `any`, `random`, `center`, `outer`, `left`, `right`, `top`, `bottom`, `fade`

**Apply changes:**
```bash
systemctl --user restart change_wallpaper.timer
```

---

### Per-Output Mode (Multi-Monitor)

**Note:** This feature is only available on systems using swww (Hyprland, Sway, KDE Plasma). Not available on GNOME or X11.

To set different random wallpapers on each monitor:

1. **Edit the script:**
   ```bash
   nano ~/.config/swww/swww.sh
   ```

2. **Set `PER_OUTPUT=1`** near the top of the file and save.

3. **Trigger the change:**
   ```bash
   systemctl --user start change_wallpaper.service
   ```

The script maintains separate image history per monitor in `~/.cache/swww-auto-setup/` to avoid repeating images consecutively on the same display.

---

### Transition Effects & Options

Choose from various transition effects:

| Effect | Description |
|--------|-------------|
| `simple` | Fade transition |
| `any` | Random center/outer with random origin |
| `random` | Random effect selection |
| `center` | Expand from center |
| `outer` | Collapse to center |
| `left/right/top/bottom` | Directional transitions |

#### Advanced Options

You can tune transition behavior:
- `--transition-fps` (default: 30)
- `--transition-step` (varies by effect)

Set via environment variables:
```bash
export SWWW_TRANSITION_FPS=60
export SWWW_TRANSITION_STEP=5
export SWWW_TRANSITION=simple
```

For more options, see: `swww img --help`

---

## Usage

### Manual Wallpaper Change

Change the wallpaper immediately without waiting for the timer:

**Using systemd:**
```bash
systemctl --user start change_wallpaper.service
```

**Or run the script directly:**
```bash
~/.config/swww/swww.sh
```

---

## Troubleshooting

### Wallpapers not changing?

1. **Verify wallpaper directory:**
   - Ensure wallpapers exist in your configured directory (default: `~/Pictures/Wallpapers`)
   - Supported formats: `png`, `jpg`, `jpeg`, `webp`, `avif`, `gif`

2. **Check service status:**
   ```bash
   systemctl --user status change_wallpaper.timer
   systemctl --user status change_wallpaper.service
   # Only if using swww (not on GNOME):
   systemctl --user status swww.service
   ```

3. **View logs:**
   ```bash
   journalctl --user -u change_wallpaper.service -f
   ```

### GNOME: No transition effects?

This is expected behavior. GNOME's compositor does not support animated wallpaper transitions through `gsettings`. Wallpapers will change instantly. If you need transition effects, consider using:
- Hyprland
- Sway
- KDE Plasma (Wayland)

### swww daemon not starting?

If you're on a wlroots-based compositor (Hyprland, Sway) and swww daemon fails:

1. **Check compositor support:**
   ```bash
   echo $XDG_CURRENT_DESKTOP
   echo $WAYLAND_DISPLAY
   ```

2. **Manually test swww:**
   ```bash
   swww-daemon &
   swww query
   ```

3. **Check logs:**
   ```bash
   journalctl --user -u swww.service -n 50
   ```

### Running on system startup

Ensure you're using a Wayland compositor and systemd user session.

**For services to run without active login:**
```bash
loginctl enable-linger "$USER"
```

**Note:** Wayland applications typically require an active graphical session.

---

## Uninstall

### Remove Auto Setup Scripts

Run the uninstaller to remove all created files:
```bash
./uninstall.sh
```

This will:
- Disable and stop all related systemd services
- Remove unit files from `~/.config/systemd/user/`
- Remove configuration from `~/.config/swww/`

#### Manual Removal (Alternative)

```bash
systemctl --user disable --now change_wallpaper.timer change_wallpaper.service swww.service
rm -f ~/.config/systemd/user/change_wallpaper.timer \
      ~/.config/systemd/user/change_wallpaper.service \
      ~/.config/systemd/user/swww.service
rm -rf ~/.config/swww
systemctl --user daemon-reload
```

---

### Remove swww Package (Optional)

If you also want to completely remove **swww** from your system:

<details>
<summary><b>Arch Linux / Arch-based systems</b></summary>

```bash
paru -R swww
# or
yay -R swww
# or if installed via pacman
sudo pacman -R swww
```
</details>

<details>
<summary><b>Debian / Ubuntu-based systems</b></summary>

```bash
sudo apt remove swww
# To also remove configuration files:
sudo apt purge swww
```
</details>

<details>
<summary><b>Fedora / Red Hat-based systems</b></summary>

```bash
sudo dnf remove swww
```
</details>

<details>
<summary><b>Manually installed (from source)</b></summary>

```bash
sudo rm /usr/local/bin/swww*
# or if you know the exact installation path
which swww  # Find the location first
sudo rm $(which swww)
```
</details>

---

## Non-Repeating Selection

The script intelligently avoids selecting the same image twice in a row by:
- Tracking the last used image in `~/.cache/swww-auto-setup/last_wallpaper`
- Excluding it from the next random selection
- In per-output mode, maintains separate history per monitor

If only one image is available, it will be reused as a fallback.



## Support

If you encounter any issues, please [open an issue](https://github.com/sinansarikaya/swww-auto-setup/issues) on GitHub.