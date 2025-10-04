#!/usr/bin/env bash

set -e

# Color output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

print_success() { echo -e "${GREEN}✓${NC} $1"; }
print_error() { echo -e "${RED}✗${NC} $1"; }
print_warning() { echo -e "${YELLOW}⚠${NC} $1"; }
print_info() { echo -e "${BLUE}ℹ${NC} $1"; }

echo ""
print_info "=== SWWW Auto Setup - Uninstaller ==="
echo ""

# Ask what to remove
read -p "Remove swww wallpaper auto-setup? (Y/n): " REMOVE_SETUP
REMOVE_SETUP=${REMOVE_SETUP:-y}

read -p "Also remove swww package from system? (y/N): " REMOVE_SWWW
REMOVE_SWWW=${REMOVE_SWWW:-n}

# Check if swww is even installed
if [[ "$REMOVE_SWWW" =~ ^[Yy]$ ]] && ! command -v swww >/dev/null 2>&1; then
    print_info "swww is not installed on this system (possibly GNOME or X11)"
    REMOVE_SWWW=n
fi

read -p "Remove wallpapers from ~/Pictures/Wallpapers? (y/N): " REMOVE_WALLPAPERS
REMOVE_WALLPAPERS=${REMOVE_WALLPAPERS:-n}

read -p "Remove cache files (~/.cache/swww-auto-setup)? (Y/n): " REMOVE_CACHE
REMOVE_CACHE=${REMOVE_CACHE:-y}

echo ""

# Remove setup
if [[ "$REMOVE_SETUP" =~ ^[Yy]$ ]]; then
    print_info "Stopping and disabling services..."
    
    systemctl --user stop change_wallpaper.timer 2>/dev/null || true
    systemctl --user stop change_wallpaper.service 2>/dev/null || true
    systemctl --user stop swww.service 2>/dev/null || true
    
    systemctl --user disable change_wallpaper.timer 2>/dev/null || true
    systemctl --user disable change_wallpaper.service 2>/dev/null || true
    systemctl --user disable swww.service 2>/dev/null || true
    
    print_info "Removing systemd service files..."
    rm -f "$HOME/.config/systemd/user/change_wallpaper.timer" 2>/dev/null || true
    rm -f "$HOME/.config/systemd/user/change_wallpaper.service" 2>/dev/null || true
    rm -f "$HOME/.config/systemd/user/swww.service" 2>/dev/null || true
    
    print_info "Removing configuration files..."
    rm -rf "$HOME/.config/swww" 2>/dev/null || true
    
    systemctl --user daemon-reload 2>/dev/null || true
    
    print_success "Auto-setup removed"
fi

# Remove cache
if [[ "$REMOVE_CACHE" =~ ^[Yy]$ ]]; then
    print_info "Removing cache files..."
    rm -rf "$HOME/.cache/swww-auto-setup" 2>/dev/null || true
    print_success "Cache removed"
fi

# Remove wallpapers
if [[ "$REMOVE_WALLPAPERS" =~ ^[Yy]$ ]]; then
    print_warning "Removing wallpapers from ~/Pictures/Wallpapers..."
    read -p "Are you sure? This cannot be undone! (yes/no): " CONFIRM
    if [ "$CONFIRM" = "yes" ]; then
        rm -rf "$HOME/Pictures/Wallpapers" 2>/dev/null || true
        print_success "Wallpapers removed"
    else
        print_info "Wallpapers kept"
    fi
fi

# Remove swww package
if [[ "$REMOVE_SWWW" =~ ^[Yy]$ ]]; then
    print_info "Removing swww package..."
    
    if [ ! -f /etc/os-release ]; then
        print_error "Cannot detect distribution"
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
                paru -R swww --noconfirm
            elif command -v yay >/dev/null 2>&1; then
                yay -R swww --noconfirm
            else
                sudo pacman -R swww --noconfirm
            fi
            ;;
            
        fedora|nobara)
            print_info "Detected: $PRETTY_NAME"
            sudo dnf remove swww -y
            ;;
            
        ubuntu|debian|pop|linuxmint|elementary|zorin)
            print_info "Detected: $PRETTY_NAME"
            sudo apt remove swww -y
            read -p "Also remove configuration files (purge)? (y/N): " PURGE
            if [[ "$PURGE" =~ ^[Yy]$ ]]; then
                sudo apt purge swww -y
            fi
            ;;
            
        opensuse*|suse)
            print_info "Detected: $PRETTY_NAME"
            sudo zypper remove swww -y
            ;;
            
        *)
            case "$DISTRO_FAMILY" in
                arch)
                    print_info "Detected Arch derivative: $PRETTY_NAME"
                    if command -v paru >/dev/null 2>&1; then
                        paru -R swww --noconfirm
                    elif command -v yay >/dev/null 2>&1; then
                        yay -R swww --noconfirm
                    else
                        sudo pacman -R swww --noconfirm
                    fi
                    ;;
                fedora)
                    sudo dnf remove swww -y
                    ;;
                debian|ubuntu)
                    sudo apt remove swww -y
                    ;;
                *)
                    print_warning "Manual removal required for $PRETTY_NAME"
                    echo ""
                    echo "If installed from source, remove with:"
                    echo "  sudo rm \$(which swww) \$(which swww-daemon)"
                    echo ""
                    echo "If installed via cargo:"
                    echo "  cargo uninstall swww"
                    echo "  rm -rf ~/.cargo/bin/swww*"
                    echo ""
                    echo "If installed to ~/.local/bin:"
                    echo "  rm -f ~/.local/bin/swww*"
                    ;;
            esac
            ;;
    esac
    
    # Check if swww still exists
    if command -v swww >/dev/null 2>&1; then
        SWWW_LOCATION=$(which swww)
        print_warning "swww still found at: $SWWW_LOCATION"
        
        # Check if it's in user directories
        if [[ "$SWWW_LOCATION" == "$HOME"* ]]; then
            read -p "Remove manually from $SWWW_LOCATION? (y/N): " MANUAL_REMOVE
            if [[ "$MANUAL_REMOVE" =~ ^[Yy]$ ]]; then
                rm -f "$SWWW_LOCATION" 2>/dev/null || true
                rm -f "$(dirname "$SWWW_LOCATION")/swww-daemon" 2>/dev/null || true
                print_success "Manually removed from $SWWW_LOCATION"
            fi
        else
            print_info "System-installed binary may require sudo to remove"
        fi
    else
        print_success "swww package removed"
    fi
fi

echo ""
print_success "Uninstallation complete!"
echo ""

# Show what's left
if [[ "$REMOVE_SETUP" =~ ^[Yy]$ ]] && [[ "$REMOVE_SWWW" =~ ^[Yy]$ ]] && [[ "$REMOVE_CACHE" =~ ^[Yy]$ ]]; then
    print_info "Everything has been removed cleanly."
    if [[ ! "$REMOVE_WALLPAPERS" =~ ^[Yy]$ ]]; then
        echo "Your wallpapers are still in ~/Pictures/Wallpapers"
    fi
else
    echo "What remains:"
    [[ ! "$REMOVE_SETUP" =~ ^[Yy]$ ]] && echo "  • Auto-setup configuration"
    [[ ! "$REMOVE_SWWW" =~ ^[Yy]$ ]] && echo "  • swww package"
    [[ ! "$REMOVE_CACHE" =~ ^[Yy]$ ]] && echo "  • Cache files"
    [[ ! "$REMOVE_WALLPAPERS" =~ ^[Yy]$ ]] && echo "  • Wallpapers"
fi

echo ""
print_info "Thank you for using swww-auto-setup! 👋"