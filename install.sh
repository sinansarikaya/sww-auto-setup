#!/usr/bin/env bash

set -e

CONFIG_DIR="$HOME/.config/swww"
SYSTEMD_DIR="$HOME/.config/systemd/user"
CACHE_DIR="$HOME/.cache/swww-auto-setup"

# Color output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

print_success() { echo -e "${GREEN}✓${NC} $1"; }
print_error() { echo -e "${RED}✗${NC} $1"; }
print_warning() { echo -e "${YELLOW}⚠${NC} $1"; }
print_info() { echo -e "${BLUE}ℹ${NC} $1"; }

# Detect environment
detect_session_type() {
    if [ -n "$WAYLAND_DISPLAY" ]; then
        echo "wayland"
    elif [ -n "$DISPLAY" ]; then
        echo "x11"
    else
        echo "unknown"
    fi
}

detect_compositor() {
    if [ -n "$HYPRLAND_INSTANCE_SIGNATURE" ]; then
        echo "hyprland"
    elif [ "$XDG_CURRENT_DESKTOP" = "KDE" ]; then
        echo "kde"
    elif pgrep -x sway >/dev/null 2>&1; then
        echo "sway"
    elif [[ "$XDG_CURRENT_DESKTOP" == *"GNOME"* ]]; then
        echo "gnome"
    elif [ "$XDG_SESSION_DESKTOP" = "gnome" ]; then
        echo "gnome"
    elif [[ "$DESKTOP_SESSION" == *"gnome"* ]]; then
        echo "gnome"
    else
        echo "unknown"
    fi
}

# Build from source
install_from_source() {
    print_info "Building swww from source (GitHub)..."
    
    local BUILD_DIR="/tmp/swww-build-$"
    
    # Ensure dependencies
    ensure_build_deps
    
    if ! command -v cargo >/dev/null 2>&1; then
        print_error "Rust/Cargo is required but not available"
        echo "Install with: curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh"
        exit 1
    fi
    
    # Clean up any existing build directory
    rm -rf "$BUILD_DIR" 2>/dev/null || true
    
    print_info "Cloning swww repository..."
    if ! git clone --depth 1 https://github.com/LGFae/swww.git "$BUILD_DIR" 2>&1; then
        print_error "Failed to clone swww repository"
        echo "Please check your internet connection and try again"
        echo "You can also try manually:"
        echo "  git clone https://github.com/LGFae/swww.git"
        echo "  cd swww && cargo build --release"
        exit 1
    fi
    
    cd "$BUILD_DIR" || {
        print_error "Failed to enter build directory"
        exit 1
    }
    
    # Verify Cargo.toml exists
    if [ ! -f "Cargo.toml" ]; then
        print_error "Cargo.toml not found - git clone may have failed"
        ls -la
        cd - >/dev/null || true
        rm -rf "$BUILD_DIR"
        exit 1
    fi
    
    print_info "Building swww (this will take a few minutes)..."
    print_info "Please be patient, this is a one-time setup..."
    
    if cargo build --release 2>&1; then
        if [ -f "target/release/swww" ] && [ -f "target/release/swww-daemon" ]; then
            print_success "Build successful!"
            
            # Install binaries
            print_info "Installing binaries to ~/.local/bin..."
            mkdir -p "$HOME/.local/bin"
            cp target/release/swww "$HOME/.local/bin/"
            cp target/release/swww-daemon "$HOME/.local/bin/"
            chmod +x "$HOME/.local/bin/swww" "$HOME/.local/bin/swww-daemon"
            
            # Add to PATH if needed
            if [[ ":$PATH:" != *":$HOME/.local/bin:"* ]]; then
                export PATH="$HOME/.local/bin:$PATH"
                
                # Add to shell config
                for rcfile in "$HOME/.bashrc" "$HOME/.zshrc" "$HOME/.profile"; do
                    if [ -f "$rcfile" ]; then
                        if ! grep -q 'export PATH="$HOME/.local/bin:$PATH"' "$rcfile"; then
                            echo '' >> "$rcfile"
                            echo '# Added by swww-auto-setup' >> "$rcfile"
                            echo 'export PATH="$HOME/.local/bin:$PATH"' >> "$rcfile"
                            print_info "Added to $(basename "$rcfile")"
                        fi
                    fi
                done
                
                print_info "Added ~/.local/bin to PATH"
                print_warning "You may need to restart your shell or run: source ~/.bashrc"
            fi
            
            # Cleanup
            cd - >/dev/null || true
            rm -rf "$BUILD_DIR"
            
            print_success "swww installed to ~/.local/bin"
            
            # Verify installation
            if command -v swww >/dev/null 2>&1; then
                print_success "swww is now available in PATH"
            else
                print_warning "swww installed but not in current PATH"
                print_info "Run: export PATH=\"\$HOME/.local/bin:\$PATH\""
            fi
        else
            print_error "Build completed but binaries not found"
            echo "Expected files:"
            echo "  - target/release/swww"
            echo "  - target/release/swww-daemon"
            echo ""
            echo "Found:"
            ls -la target/release/ 2>/dev/null || echo "  (target/release directory not found)"
            cd - >/dev/null || true
            rm -rf "$BUILD_DIR"
            exit 1
        fi
    else
        print_error "Build failed"
        echo ""
        echo "Common causes:"
        echo "  1. Missing system dependencies"
        echo "  2. Outdated Rust version"
        echo "  3. Low disk space"
        echo ""
        echo "Try updating Rust:"
        echo "  rustup update"
        echo ""
        echo "Or check build logs above for specific errors"
        cd - >/dev/null || true
        rm -rf "$BUILD_DIR"
        exit 1
    fi
}

ensure_build_deps() {
    local missing_deps=()
    
    # Check for required tools
    command -v git >/dev/null 2>&1 || missing_deps+=("git")
    command -v pkg-config >/dev/null 2>&1 || missing_deps+=("pkg-config")
    command -v curl >/dev/null 2>&1 || missing_deps+=("curl")
    
    if [ ${#missing_deps[@]} -gt 0 ]; then
        print_warning "Missing dependencies: ${missing_deps[*]}"
        print_info "Installing build dependencies..."
        
        if command -v dnf >/dev/null 2>&1; then
            sudo dnf install git lz4-devel pkg-config curl -y
        elif command -v apt >/dev/null 2>&1; then
            sudo apt update
            sudo apt install git build-essential liblz4-dev pkg-config libwayland-dev wayland-protocols curl -y
        elif command -v pacman >/dev/null 2>&1; then
            sudo pacman -S git lz4 pkg-config curl --noconfirm
        elif command -v zypper >/dev/null 2>&1; then
            sudo zypper install git liblz4-devel pkg-config curl -y
        else
            print_error "Cannot install dependencies automatically"
            echo "Please install manually: git, pkg-config, wayland development libraries"
            exit 1
        fi
        
        # Verify git installation
        if ! command -v git >/dev/null 2>&1; then
            print_error "git installation failed"
            exit 1
        fi
        
        print_success "Build dependencies installed"
    fi
    
    # Ensure wayland development libraries are installed (needed for swww build)
    if command -v apt >/dev/null 2>&1; then
        # Check if wayland-protocols is installed
        if ! dpkg -l | grep -q "wayland-protocols"; then
            print_info "Installing Wayland development libraries..."
            sudo apt install -y libwayland-dev wayland-protocols build-essential liblz4-dev
            print_success "Wayland libraries installed"
        fi
    elif command -v dnf >/dev/null 2>&1; then
        if ! rpm -q wayland-protocols >/dev/null 2>&1; then
            print_info "Installing Wayland development libraries..."
            sudo dnf install -y wayland-devel wayland-protocols-devel lz4-devel
            print_success "Wayland libraries installed"
        fi
    elif command -v pacman >/dev/null 2>&1; then
        if ! pacman -Q wayland-protocols >/dev/null 2>&1; then
            print_info "Installing Wayland development libraries..."
            sudo pacman -S --noconfirm wayland wayland-protocols lz4
            print_success "Wayland libraries installed"
        fi
    fi
    
    # Check Rust version and install/update if needed
    ensure_rust_version
}

ensure_rust_version() {
    local MIN_RUST_VERSION="1.77.0"
    local CURRENT_RUST_VERSION=""
    
    if command -v cargo >/dev/null 2>&1; then
        CURRENT_RUST_VERSION=$(cargo --version 2>/dev/null | awk '{print $2}')
        print_info "Current Rust version: $CURRENT_RUST_VERSION"
        
        # Check if version is sufficient (simplified check)
        if cargo --version 2>/dev/null | grep -E "cargo (1\.(7[7-9]|[8-9][0-9])|[2-9]\.)" >/dev/null; then
            print_success "Rust version is sufficient"
            return 0
        else
            print_warning "Rust version is too old (need 1.77+, found $CURRENT_RUST_VERSION)"
            print_info "Ubuntu's packaged Rust is outdated. Installing latest via rustup..."
        fi
    else
        print_info "Rust not found, installing via rustup..."
    fi
    
    # Install or update Rust via rustup
    if command -v rustup >/dev/null 2>&1; then
        print_info "Updating Rust via rustup..."
        rustup update stable
        rustup default stable
    else
        print_info "Installing rustup (official Rust installer)..."
        print_warning "This will download and install the latest Rust toolchain"
        
        # Download and run rustup
        if curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --default-toolchain stable; then
            # Source cargo env
            if [ -f "$HOME/.cargo/env" ]; then
                source "$HOME/.cargo/env"
                export PATH="$HOME/.cargo/bin:$PATH"
            fi
            print_success "rustup installed successfully"
        else
            print_error "Failed to install rustup"
            echo ""
            echo "Please install Rust manually:"
            echo "  curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh"
            exit 1
        fi
    fi
    
    # Verify cargo is now available
    if ! command -v cargo >/dev/null 2>&1; then
        # Try to source cargo env
        if [ -f "$HOME/.cargo/env" ]; then
            source "$HOME/.cargo/env"
            export PATH="$HOME/.cargo/bin:$PATH"
        fi
    fi
    
    if command -v cargo >/dev/null 2>&1; then
        local NEW_VERSION=$(cargo --version 2>/dev/null | awk '{print $2}')
        print_success "Rust is ready (version: $NEW_VERSION)"
    else
        print_error "Rust installation failed"
        echo "Please restart your shell and run the installer again"
        exit 1
    fi
}

# Check and install swww
check_and_install_swww() {
    local SESSION_TYPE=$(detect_session_type)
    local COMPOSITOR=$(detect_compositor)
    
    if [ "$SESSION_TYPE" = "x11" ]; then
        print_warning "X11 session detected. swww is for Wayland only."
        print_info "Will use fallback wallpaper setters (feh/nitrogen) for X11."
        return 0
    fi
    
    # GNOME doesn't need swww, it uses gsettings
    if [ "$COMPOSITOR" = "gnome" ]; then
        print_info "GNOME detected - swww not required (will use gsettings)"
        if command -v gsettings >/dev/null 2>&1; then
            print_success "gsettings available for wallpaper management"
            return 0
        else
            print_error "gsettings not found - required for GNOME wallpaper management"
            exit 1
        fi
    fi
    
    # KDE Plasma can use its own wallpaper system, but swww provides better effects
    # So we'll still try to install swww, but fall back to plasma-apply-wallpaperimage if needed
    if [ "$COMPOSITOR" = "kde" ]; then
        if command -v plasma-apply-wallpaperimage >/dev/null 2>&1; then
            print_info "KDE Plasma detected - plasma-apply-wallpaperimage available as fallback"
            # Continue to try installing swww for better transition effects
        fi
    fi
    
    if command -v swww >/dev/null 2>&1; then
        print_success "swww is already installed ($(swww --version 2>/dev/null || echo 'version unknown'))"
        return 0
    fi
    
    print_warning "swww not found. Attempting to install..."
    
    # Detect distro
    if [ ! -f /etc/os-release ]; then
        print_error "Cannot detect Linux distribution"
        echo "Please install swww manually from: https://github.com/LGFae/swww"
        exit 1
    fi
    
    . /etc/os-release
    
    # Check ID_LIKE for derivative distros
    DISTRO_FAMILY="$ID"
    if [ -n "$ID_LIKE" ]; then
        for family in $ID_LIKE; do
            case "$family" in
                arch|fedora|debian|ubuntu|opensuse|suse)
                    DISTRO_FAMILY="$family"
                    break
                    ;;
            esac
        done
    fi
    
    case "$ID" in
        arch|manjaro|endeavouros|garuda|cachyos|artix)
            print_info "Detected: $PRETTY_NAME (Arch-based)"
            if command -v paru >/dev/null 2>&1; then
                paru -S swww --noconfirm
            elif command -v yay >/dev/null 2>&1; then
                yay -S swww --noconfirm
            else
                sudo pacman -S swww --noconfirm
            fi
            ;;
            
        fedora|nobara)
            print_info "Detected: $PRETTY_NAME"
            print_warning "swww is not in Fedora's official repos"
            print_info "Installing via COPR repository..."
            
            # Enable COPR repo for swww
            if sudo dnf copr enable errornointernet/swww -y 2>&1 | tee /tmp/copr_output.log; then
                if sudo dnf install swww -y 2>&1; then
                    print_success "swww installed from COPR"
                else
                    print_warning "COPR package install failed, building from source..."
                    install_from_source
                fi
            else
                print_warning "COPR repository not available, building from source..."
                install_from_source
            fi
            ;;
            
        ubuntu|debian|pop|linuxmint|elementary|zorin)
            print_info "Detected: $PRETTY_NAME"
            print_warning "swww is not available in official repos"
            install_from_source
            ;;
            
        opensuse*|suse)
            print_info "Detected: $PRETTY_NAME"
            print_warning "Attempting to install via zypper..."
            if ! sudo zypper install swww -y 2>/dev/null; then
                print_warning "Package not found, building from source..."
                install_from_source
            fi
            ;;
            
        gentoo)
            print_info "Detected: $PRETTY_NAME"
            print_info "For Gentoo, add to package.accept_keywords and emerge:"
            echo "  sudo emerge --ask gui-apps/swww"
            exit 1
            ;;
            
        nixos)
            print_info "Detected: $PRETTY_NAME"
            print_error "On NixOS, add to your configuration.nix:"
            echo "  environment.systemPackages = with pkgs; [ swww ];"
            echo "Then run: sudo nixos-rebuild switch"
            exit 1
            ;;
            
        *)
            # Check ID_LIKE for derivatives
            case "$DISTRO_FAMILY" in
                arch)
                    print_info "Detected Arch derivative: $PRETTY_NAME"
                    if command -v paru >/dev/null 2>&1; then
                        paru -S swww --noconfirm
                    elif command -v yay >/dev/null 2>&1; then
                        yay -S swww --noconfirm
                    else
                        sudo pacman -S swww --noconfirm
                    fi
                    ;;
                fedora)
                    print_info "Detected Fedora derivative: $PRETTY_NAME"
                    print_warning "Attempting COPR install..."
                    if sudo dnf copr enable errornointernet/swww -y 2>&1 && sudo dnf install swww -y 2>&1; then
                        print_success "Installed from COPR"
                    else
                        install_from_source
                    fi
                    ;;
                *)
                    print_warning "Unsupported distro: $PRETTY_NAME"
                    install_from_source
                    ;;
            esac
            ;;
    esac
    
    # Verify installation
    if command -v swww >/dev/null 2>&1; then
        local version=$(swww --version 2>/dev/null | head -n1 || echo "version unknown")
        print_success "swww installed successfully ($version)"
        return 0
    else
        print_error "Failed to install swww"
        echo ""
        echo "Manual installation options:"
        echo "1. Build from source:"
        echo "   git clone https://github.com/LGFae/swww"
        echo "   cd swww && cargo build --release"
        echo "   sudo cp target/release/swww* /usr/local/bin/"
        echo ""
        echo "2. Download pre-built binary from:"
        echo "   https://github.com/LGFae/swww/releases"
        exit 1
    fi
}

# Check for X11 fallback tools
check_x11_fallback() {
    local SESSION_TYPE=$(detect_session_type)
    
    if [ "$SESSION_TYPE" = "x11" ]; then
        if command -v feh >/dev/null 2>&1; then
            print_success "X11 fallback: feh is available"
            return 0
        elif command -v nitrogen >/dev/null 2>&1; then
            print_success "X11 fallback: nitrogen is available"
            return 0
        else
            print_warning "No X11 wallpaper setter found"
            read -p "Install feh? (Y/n): " INSTALL_FEH
            if [ -z "$INSTALL_FEH" ] || [ "$INSTALL_FEH" = "y" ] || [ "$INSTALL_FEH" = "Y" ]; then
                if command -v dnf >/dev/null 2>&1; then
                    sudo dnf install feh -y
                elif command -v apt >/dev/null 2>&1; then
                    sudo apt install feh -y
                elif command -v pacman >/dev/null 2>&1; then
                    sudo pacman -S feh --noconfirm
                fi
            fi
        fi
    fi
}

# Main installation
print_info "=== SWWW Auto Setup - Enhanced Installer ==="
echo ""

SESSION_TYPE=$(detect_session_type)
COMPOSITOR=$(detect_compositor)

print_info "Session: $SESSION_TYPE"
print_info "Compositor: $COMPOSITOR"
echo ""

# Check and install dependencies
check_and_install_swww
check_x11_fallback

echo ""
mkdir -p "$CONFIG_DIR"
mkdir -p "$SYSTEMD_DIR"
mkdir -p "$CACHE_DIR"

# Ask for wallpaper change interval
read -p "Choose wallpaper change interval (10m/30m/1h/1d) [default=1h]: " INTERVAL
INTERVAL=${INTERVAL:-1h}

# Check if transitions are supported
SUPPORTS_TRANSITIONS=false
if [ "$SESSION_TYPE" = "wayland" ] && [ "$COMPOSITOR" != "gnome" ]; then
    SUPPORTS_TRANSITIONS=true
fi

# Ask for transition effect (only if supported)
if [ "$SUPPORTS_TRANSITIONS" = "true" ]; then
    read -p "Choose transition effect (simple/any/random/center/outer/left/right/top/bottom/fade) [default=any]: " EFFECT
    EFFECT=${EFFECT:-any}
else
    EFFECT="none"
    if [ "$COMPOSITOR" = "gnome" ]; then
        print_info "GNOME does not support transition effects - wallpapers will change instantly"
    elif [ "$SESSION_TYPE" = "x11" ]; then
        print_info "X11 does not support transition effects - wallpapers will change instantly"
    fi
fi

# Ask for wallpapers directory
read -p "Wallpapers directory [default=$HOME/Pictures/Wallpapers]: " WALLPAPERS_DIR_INPUT
WALLPAPERS_DIR_INPUT=${WALLPAPERS_DIR_INPUT:-"$HOME/Pictures/Wallpapers"}
mkdir -p "$WALLPAPERS_DIR_INPUT"

# Ask for per-output mode (only for swww-compatible systems)
if [ "$SUPPORTS_TRANSITIONS" = "true" ]; then
    read -p "Enable per-output wallpapers? (y/N): " PER_OUTPUT_ANSWER
    case "$PER_OUTPUT_ANSWER" in
      y|Y) PER_OUTPUT_VAL=1 ;;
      *)   PER_OUTPUT_VAL=0 ;;
    esac
else
    PER_OUTPUT_VAL=0
    print_info "Per-output wallpapers not available on this system"
fi

# Ask to copy demo wallpapers
read -p "Use demo wallpapers from this repo? (Y/n): " DEMO_ANSWER
REPO_DIR="$(cd "$(dirname "$0")" && pwd)"
if [ -z "$DEMO_ANSWER" ] || [ "$DEMO_ANSWER" = "y" ] || [ "$DEMO_ANSWER" = "Y" ]; then
  if [ -d "$REPO_DIR/Wallpapers" ]; then
    mkdir -p "$WALLPAPERS_DIR_INPUT"
    cp -r -n "$REPO_DIR/Wallpapers/"* "$WALLPAPERS_DIR_INPUT" 2>/dev/null || true
    print_success "Demo wallpapers copied"
  fi
fi

# Create wallpaper change script
cat > "$CONFIG_DIR/swww.sh" <<'SCRIPTEOF'
#!/usr/bin/env bash
set -e

EFFECT="__EFFECT__"
WALLPAPERS_DIR="__WALLPAPERS_DIR__"

CACHE_DIR="$HOME/.cache/swww-auto-setup"
LAST_FILE="$CACHE_DIR/last_wallpaper"
mkdir -p "$CACHE_DIR"

PER_OUTPUT=__PER_OUTPUT__

# Detect session type
detect_session_type() {
    if [ -n "$WAYLAND_DISPLAY" ]; then
        echo "wayland"
    elif [ -n "$DISPLAY" ]; then
        echo "x11"
    else
        echo "unknown"
    fi
}

SESSION_TYPE=$(detect_session_type)

if [ ! -d "$WALLPAPERS_DIR" ]; then
  echo "Wallpapers directory not found: $WALLPAPERS_DIR" >&2
  exit 1
fi

BACKEND=""

if [ "$SESSION_TYPE" = "wayland" ]; then
    # Try swww for Wayland
    if command -v swww >/dev/null 2>&1; then
        if swww query >/dev/null 2>&1; then
            BACKEND="swww"
        else
            # Try to start daemon with retry logic
            (swww-daemon >/dev/null 2>&1 &)
            sleep 0.5
            for i in {1..5}; do
                if swww query >/dev/null 2>&1; then
                    BACKEND="swww"
                    break
                fi
                sleep 0.3
            done
        fi
    fi
    
    # KDE Plasma Wayland fallback
    if [ -z "$BACKEND" ] && command -v plasma-apply-wallpaperimage >/dev/null 2>&1; then
        BACKEND="plasma"
    fi
    
    # GNOME Wayland fallback
    if [ -z "$BACKEND" ] && command -v gsettings >/dev/null 2>&1; then
        # Check if running GNOME (handles ubuntu:GNOME, GNOME, etc.)
        if echo "$XDG_CURRENT_DESKTOP" | grep -qi "gnome"; then
            BACKEND="gnome"
        fi
    fi
elif [ "$SESSION_TYPE" = "x11" ]; then
    # X11 fallback
    if command -v feh >/dev/null 2>&1; then
        BACKEND="feh"
    elif command -v nitrogen >/dev/null 2>&1; then
        BACKEND="nitrogen"
    fi
fi

if [ -z "$BACKEND" ]; then
  echo "No supported wallpaper backend found for $SESSION_TYPE" >&2
  exit 1
fi

# Discover images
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
   -o -iname "*.svg" \) 2>/dev/null)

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
  local used_list="$3"
  local last_val=""
  if [ -f "$last_ref" ]; then
    last_val=$(cat "$last_ref" 2>/dev/null || true)
  fi
  local candidates
  candidates="$all_list"
  if [ -n "$last_val" ]; then
    candidates=$(echo "$candidates" | grep -vxF "$last_val" || true)
  fi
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

# Safe swww command with retry
safe_swww_img() {
    local max_retries=3
    local retry_delay=1
    
    for i in $(seq 1 $max_retries); do
        if swww img "$@" 2>/dev/null; then
            return 0
        fi
        [ $i -lt $max_retries ] && sleep $retry_delay
    done
    
    echo "Failed to set wallpaper after $max_retries attempts" >&2
    return 1
}

if [ "$PER_OUTPUT" -eq 1 ] && [ "$BACKEND" = "swww" ]; then
  # Per-output selection
  detect_outputs() {
    swww query 2>/dev/null | awk -F '"' '/^Output /{print $2}'
    swww query 2>/dev/null | awk '/^Output /{print $2}' | sed 's/[":]//g'
    if command -v hyprctl >/dev/null 2>&1; then
      hyprctl monitors 2>/dev/null | awk '/^Monitor /{print $2}' | sed 's/://'
    fi
  }
  mapfile -t outputs < <(detect_outputs | sed '/^$/d' | sort -u)
  
  if [ ${#outputs[@]} -eq 0 ]; then
    WALLPAPER=$(pick_non_repeating "$LAST_FILE" "$ALL_FILES" "")
    if [ "$EFFECT" != "none" ]; then
      safe_swww_img "$WALLPAPER" --transition-type "$EFFECT"
    else
      safe_swww_img "$WALLPAPER"
    fi
    echo "$WALLPAPER" > "$LAST_FILE"
  else
    used_this_run=""
    for out in "${outputs[@]}"; do
      safe_out=$(echo "$out" | tr '/ ' '__')
      per_last="$CACHE_DIR/last_${safe_out}"
      WALLPAPER=$(pick_non_repeating "$per_last" "$ALL_FILES" "$used_this_run")
      if [ "$EFFECT" != "none" ]; then
        safe_swww_img -o "$out" "$WALLPAPER" --transition-type "$EFFECT"
      else
        safe_swww_img -o "$out" "$WALLPAPER"
      fi
      echo "$WALLPAPER" > "$per_last"
      used_this_run=$(printf "%s\n%s" "$used_this_run" "$WALLPAPER" | sed '/^$/d')
    done
    echo "$WALLPAPER" > "$LAST_FILE"
  fi
else
  # Single selection
  WALLPAPER=$(pick_non_repeating "$LAST_FILE" "$ALL_FILES" "")
  
  case "$BACKEND" in
    swww)
      if [ "$EFFECT" != "none" ]; then
        safe_swww_img "$WALLPAPER" --transition-type "$EFFECT"
      else
        safe_swww_img "$WALLPAPER"
      fi
      ;;
    plasma)
      plasma-apply-wallpaperimage "$WALLPAPER"
      ;;
    gnome)
      gsettings set org.gnome.desktop.background picture-uri "file://$WALLPAPER"
      gsettings set org.gnome.desktop.background picture-uri-dark "file://$WALLPAPER"
      ;;
    feh)
      feh --bg-scale "$WALLPAPER"
      ;;
    nitrogen)
      nitrogen --set-zoom-fill "$WALLPAPER"
      ;;
  esac
  
  echo "$WALLPAPER" > "$LAST_FILE"
fi
SCRIPTEOF

sed -i "s|__EFFECT__|$EFFECT|" "$CONFIG_DIR/swww.sh"
sed -i "s|__WALLPAPERS_DIR__|$WALLPAPERS_DIR_INPUT|" "$CONFIG_DIR/swww.sh"
sed -i "s|__PER_OUTPUT__|$PER_OUTPUT_VAL|" "$CONFIG_DIR/swww.sh"
chmod +x "$CONFIG_DIR/swww.sh"

# Create swww.service (only for Wayland and non-GNOME compositors)
NEEDS_SWWW_DAEMON=false
IS_GNOME=false
if echo "$XDG_CURRENT_DESKTOP" | grep -qi "gnome"; then
    IS_GNOME=true
fi

if [ "$SESSION_TYPE" = "wayland" ] && [ "$IS_GNOME" = "false" ]; then
    NEEDS_SWWW_DAEMON=true
    # Detect swww binary location
    SWWW_DAEMON_PATH=$(command -v swww-daemon)
    if [ -z "$SWWW_DAEMON_PATH" ]; then
        print_warning "swww-daemon not found in PATH, using default location"
        SWWW_DAEMON_PATH="/usr/bin/swww-daemon"
    fi

cat > "$SYSTEMD_DIR/swww.service" <<EOF 
[Unit]
Description=Start swww daemon
Wants=graphical-session.target
PartOf=graphical-session.target
After=graphical-session.target

[Service]
Type=simple
ExecStartPre=/bin/sh -c 'systemctl --user import-environment WAYLAND_DISPLAY XDG_CURRENT_DESKTOP'
ExecStart=$SWWW_DAEMON_PATH
Restart=on-failure
RestartSec=3

[Install]
WantedBy=graphical-session.target
EOF
    print_info "swww.service created (daemon path: $SWWW_DAEMON_PATH)"
elif [ "$IS_GNOME" = "true" ]; then
    print_info "GNOME detected - using gsettings for wallpaper management (swww daemon not needed)"
fi

# Create change_wallpaper.service
cat > "$SYSTEMD_DIR/change_wallpaper.service" <<EOF
[Unit]
Description=Change wallpaper
$([ "$NEEDS_SWWW_DAEMON" = "true" ] && echo "Requires=swww.service" || echo "")
$([ "$NEEDS_SWWW_DAEMON" = "true" ] && echo "After=swww.service" || echo "")

[Service]
Type=oneshot
ExecStart=/bin/bash %h/.config/swww/swww.sh
PassEnvironment=DISPLAY WAYLAND_DISPLAY XDG_RUNTIME_DIR SWWW_TRANSITION_FPS SWWW_TRANSITION_STEP SWWW_TRANSITION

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

[Install]
WantedBy=timers.target
EOF

# Apply changes
echo ""
print_info "Applying systemd user changes..."
systemctl --user daemon-reload 2>/dev/null || true
systemctl --user import-environment DISPLAY WAYLAND_DISPLAY XDG_RUNTIME_DIR 2>/dev/null || true

if [ "$NEEDS_SWWW_DAEMON" = "true" ]; then
    print_info "Starting swww daemon..."
    systemctl --user enable swww.service 2>/dev/null || print_warning "Could not enable swww.service"
    systemctl --user restart swww.service 2>/dev/null || print_warning "Could not start swww.service"
    
    # Wait for daemon to be ready
    sleep 1
    if swww query >/dev/null 2>&1; then
        print_success "swww daemon is running"
    else
        print_warning "swww daemon might not be running properly"
        print_info "You can start it manually with: systemctl --user start swww.service"
        print_info "Or directly: swww-daemon &"
    fi
fi

systemctl --user enable change_wallpaper.timer 2>/dev/null || print_warning "Could not enable timer"
systemctl --user start change_wallpaper.timer 2>/dev/null || print_warning "Could not start timer"

# Trigger immediate wallpaper change
print_info "Setting initial wallpaper..."
systemctl --user restart change_wallpaper.service 2>/dev/null || print_warning "Could not set initial wallpaper"

echo ""
print_success "Installation complete!"
echo ""
echo "Configuration:"
echo "  • Wallpapers: $WALLPAPERS_DIR_INPUT"
echo "  • Interval: $INTERVAL"
if [ "$EFFECT" != "none" ]; then
    echo "  • Effect: $EFFECT"
else
    echo "  • Effect: Not supported (instant change)"
fi
echo "  • Session: $SESSION_TYPE"
if [ "$NEEDS_SWWW_DAEMON" = "true" ]; then
    SWWW_STATUS=$(systemctl --user is-active swww.service 2>/dev/null || echo "inactive")
    echo "  • swww daemon: $SWWW_STATUS"
    echo "  • Backend: swww"
elif [ "$IS_GNOME" = "true" ]; then
    echo "  • Backend: gsettings (GNOME)"
else
    echo "  • Backend: $(command -v swww >/dev/null 2>&1 && echo 'swww' || echo 'fallback')"
fi
echo ""
echo "Useful commands:"
echo "  • Check timer: systemctl --user status change_wallpaper.timer"
if [ "$NEEDS_SWWW_DAEMON" = "true" ]; then
    echo "  • Check daemon: systemctl --user status swww.service"
fi
echo "  • Change now: systemctl --user start change_wallpaper.service"
echo "  • View logs: journalctl --user -u change_wallpaper.service -f"
if [ "$NEEDS_SWWW_DAEMON" = "true" ]; then
    echo "  • Restart daemon: systemctl --user restart swww.service"
    echo "  • Stop all: systemctl --user stop change_wallpaper.timer swww.service"
else
    echo "  • Stop timer: systemctl --user stop change_wallpaper.timer"
fi
echo ""
if [ "$NEEDS_SWWW_DAEMON" = "true" ] && [ "$(systemctl --user is-active swww.service 2>/dev/null)" != "active" ]; then
    print_warning "If wallpapers don't change automatically, try:"
    echo "  1. systemctl --user restart swww.service"
    echo "  2. Or manually: swww-daemon &"
fi
echo ""
print_info "Enjoy your dynamic wallpapers! 🎨"