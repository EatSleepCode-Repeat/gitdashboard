#!/usr/bin/env bash
# =============================================================================
# gitdash installer
# Supports: macOS, Linux, Windows (Git Bash / WSL)
# Usage: ./install.sh
# =============================================================================

set -e

GITDASH_VERSION="1.0.0"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCRIPT_SRC="${SCRIPT_DIR}/gitdash.sh"

# Colors
RED='\033[1;31m'
GREEN='\033[1;32m'
YELLOW='\033[1;33m'
CYAN='\033[1;36m'
WHITE='\033[1;37m'
BOLD='\033[1m'
RESET='\033[0m'

# =============================================================================
# PLATFORM DETECTION
# =============================================================================
detect_os() {
    case "$(uname -s)" in
        Linux*)  echo "linux" ;;
        Darwin*) echo "mac" ;;
        CYGWIN*|MINGW*|MSYS*) echo "windows" ;;
        *) echo "unknown" ;;
    esac
}

OS=$(detect_os)

# =============================================================================
# PRINTING HELPERS
# =============================================================================
info()    { echo -e "${CYAN}  ➤ $*${RESET}"; }
success() { echo -e "${GREEN}  ✓ $*${RESET}"; }
warn()    { echo -e "${YELLOW}  ⚠ $*${RESET}"; }
error()   { echo -e "${RED}  ✗ $*${RESET}"; }
step()    { echo -e "\n${WHITE}${BOLD}$*${RESET}"; }

# =============================================================================
# CHECKS
# =============================================================================
check_git() {
    if ! command -v git &>/dev/null; then
        error "Git is not installed. Please install git first:"
        echo ""
        echo "  macOS:   brew install git"
        echo "  Ubuntu:  sudo apt install git"
        echo "  Windows: https://git-scm.com/download/win"
        echo ""
        exit 1
    fi
    success "Git found: $(git --version)"
}

check_bash_version() {
    local bash_major
    bash_major="${BASH_VERSINFO[0]}"
    if [ "$bash_major" -lt 4 ]; then
        warn "Bash version ${BASH_VERSION} detected. Some features work best with Bash 4+."
        if [ "$OS" = "mac" ]; then
            warn "macOS ships with Bash 3. Upgrade with: brew install bash"
        fi
    else
        success "Bash ${BASH_VERSION} found"
    fi
}

check_source() {
    if [ ! -f "$SCRIPT_SRC" ]; then
        error "gitdash.sh not found at: $SCRIPT_SRC"
        error "Make sure you're running install.sh from inside the cloned repo."
        exit 1
    fi
    success "Source script found"
}

# =============================================================================
# INSTALL METHODS
# =============================================================================

# Try to find the best install dir (one that's already on PATH)
find_install_dir() {
    local candidates=()

    if [ "$OS" = "mac" ] || [ "$OS" = "linux" ]; then
        candidates=(
            "$HOME/.local/bin"
            "$HOME/bin"
            "/usr/local/bin"
        )
    elif [ "$OS" = "windows" ]; then
        candidates=(
            "$HOME/bin"
            "/usr/local/bin"
            "$HOME/.local/bin"
        )
    fi

    # Return first candidate that already exists on PATH
    for dir in "${candidates[@]}"; do
        if [[ ":$PATH:" == *":$dir:"* ]] && [ -w "$dir" ]; then
            echo "$dir"
            return
        fi
    done

    # Return first writable candidate even if not on PATH yet
    for dir in "${candidates[@]}"; do
        if [ -d "$dir" ] && [ -w "$dir" ]; then
            echo "$dir"
            return
        fi
        if [ ! -d "$dir" ]; then
            mkdir -p "$dir" 2>/dev/null && echo "$dir" && return
        fi
    done

    # Fallback
    echo "$HOME/.local/bin"
}

install_to_path() {
    local install_dir
    install_dir=$(find_install_dir)
    local install_path="${install_dir}/gitdash"

    mkdir -p "$install_dir"

    info "Installing to: ${install_path}"
    cp "$SCRIPT_SRC" "$install_path"
    chmod +x "$install_path"
    success "Installed gitdash to ${install_path}"

    # Ensure the directory is on PATH
    ensure_on_path "$install_dir"
}

ensure_on_path() {
    local dir="$1"

    if [[ ":$PATH:" == *":$dir:"* ]]; then
        success "${dir} is already on PATH"
        return
    fi

    warn "${dir} is not on PATH — adding it..."

    local shell_config=""
    local shell_name
    shell_name=$(basename "${SHELL:-bash}")

    case "$shell_name" in
        zsh)  shell_config="$HOME/.zshrc" ;;
        bash)
            if [ "$OS" = "mac" ]; then
                shell_config="$HOME/.bash_profile"
            else
                shell_config="$HOME/.bashrc"
            fi
            ;;
        fish) shell_config="$HOME/.config/fish/config.fish" ;;
        *)    shell_config="$HOME/.profile" ;;
    esac

    local export_line='export PATH="'"$dir"':$PATH"'

    if [ -n "$shell_config" ]; then
        echo "" >> "$shell_config"
        echo "# Added by gitdash installer" >> "$shell_config"
        echo "$export_line" >> "$shell_config"
        success "Added to ${shell_config}"
        warn "Restart your terminal or run: source ${shell_config}"
    else
        warn "Add this line to your shell config manually:"
        echo ""
        echo "  ${export_line}"
        echo ""
    fi
}

# Windows-specific: create a .bat wrapper for native CMD
install_windows_wrapper() {
    if [ "$OS" != "windows" ]; then return; fi

    local bat_path
    bat_path="$(cygpath -w "$HOME/bin/gitdash.bat" 2>/dev/null || echo "$HOME/bin/gitdash.bat")"

    cat > "$HOME/bin/gitdash.bat" <<'EOF'
@echo off
bash "%USERPROFILE%\bin\gitdash" %*
EOF
    info "Created Windows CMD wrapper: gitdash.bat"
}

# =============================================================================
# UNINSTALL
# =============================================================================
uninstall() {
    step "🗑️  Uninstalling gitdash..."
    local locations=(
        "$HOME/.local/bin/gitdash"
        "$HOME/bin/gitdash"
        "/usr/local/bin/gitdash"
        "$HOME/bin/gitdash.bat"
    )
    local removed=0
    for loc in "${locations[@]}"; do
        if [ -f "$loc" ]; then
            rm -f "$loc"
            success "Removed: ${loc}"
            removed=$((removed + 1))
        fi
    done

    if [ "$removed" -eq 0 ]; then
        warn "No gitdash installation found."
    else
        success "gitdash uninstalled."
    fi
    exit 0
}

# =============================================================================
# MAIN
# =============================================================================
print_banner() {
    echo ""
    echo -e "${CYAN}╔══════════════════════════════════════════════════════════════╗${RESET}"
    echo -e "${CYAN}║${RESET}             ${BOLD}${WHITE}🚀 gitdash Installer v${GITDASH_VERSION} 🚀${RESET}               ${CYAN}║${RESET}"
    echo -e "${CYAN}╚══════════════════════════════════════════════════════════════╝${RESET}"
    echo ""
    echo -e "  OS detected: ${GREEN}${OS}${RESET}  |  Shell: ${GREEN}${SHELL:-unknown}${RESET}"
    echo ""
}

print_success() {
    echo ""
    echo -e "${GREEN}╔══════════════════════════════════════════════════════════════╗${RESET}"
    echo -e "${GREEN}║${RESET}                ${BOLD}${WHITE}✅  Installation complete! ✅${RESET}                 ${GREEN}║${RESET}"
    echo -e "${GREEN}╚══════════════════════════════════════════════════════════════╝${RESET}"
    echo ""
    echo -e "  Run ${BOLD}${CYAN}gitdash${RESET} from inside any Git repository."
    echo ""
    echo -e "  ${YELLOW}Tip:${RESET} If 'gitdash' isn't found, restart your terminal"
    echo -e "       or run: ${DIM}source ~/.bashrc${RESET} (or your shell config)"
    echo ""
}

main() {
    # Handle flags
    case "${1:-}" in
        --uninstall|-u) uninstall ;;
        --help|-h)
            echo "Usage: ./install.sh [--uninstall]"
            echo ""
            echo "  (no args)     Install gitdash"
            echo "  --uninstall   Remove gitdash"
            exit 0
            ;;
    esac

    print_banner

    step "1️⃣  Checking requirements..."
    check_git
    check_bash_version
    check_source

    step "2️⃣  Installing..."
    install_to_path
    install_windows_wrapper

    print_success
}

main "$@"
