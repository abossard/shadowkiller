#!/usr/bin/env bash
# install_brew.sh — bootstrap Homebrew on macOS.

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
  echo "install_brew.sh is a library; source it from install_macos.sh." >&2
  exit 2
fi

install_brew() {
  log_step "Homebrew"

  if have brew; then
    log_skip "Homebrew already installed: $(brew --version | head -n1)"
    return 0
  fi

  log_warn "Homebrew is not installed. It is the macOS package manager this installer relies on."
  log_warn "Installer URL: https://brew.sh (official upstream)"
  if ! confirm "Install Homebrew now?"; then
    die "install_brew (declined by user; nothing else can proceed without brew)"
  fi

  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)" \
    || die "install_brew (Homebrew installer exited non-zero)"

  # On Apple Silicon, brew lives at /opt/homebrew/bin which may not be on PATH yet.
  if ! have brew; then
    if [[ -x /opt/homebrew/bin/brew ]]; then
      eval "$(/opt/homebrew/bin/brew shellenv)"
      log_warn "To make brew permanent: add 'eval \"\$(/opt/homebrew/bin/brew shellenv)\"' to ~/.zprofile"
    elif [[ -x /usr/local/bin/brew ]]; then
      eval "$(/usr/local/bin/brew shellenv)"
    fi
  fi
}
