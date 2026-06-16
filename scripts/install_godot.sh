#!/usr/bin/env bash
# install_godot.sh — install Godot 4 .NET via Homebrew cask 'godot-mono'.
# Research-verified facts:
#   - Cask name: godot-mono (auto-installs dotnet-sdk cask)
#   - Current stable: 4.6.3
#   - Universal binary (ARM64 + Intel)
#   - macOS minimum: 11 (Big Sur)

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
  echo "install_godot.sh is a library; source it from install_macos.sh." >&2
  exit 2
fi

install_godot() {
  log_step "Godot 4 .NET (godot-mono cask)"

  if have_cask godot-mono; then
    log_skip "godot-mono cask already installed"
  else
    if ! confirm "Install godot-mono cask (~150 MB editor + dotnet-sdk dependency, ~400 MB total)?"; then
      log_warn "Skipped godot-mono. Godot will be reported as MISSING by the doctor."
      return 0
    fi
    brew install --cask godot-mono \
      || die "install_godot (brew install --cask godot-mono failed)"
  fi

  if have godot-mono; then
    log_ok "godot-mono shim found: $(command -v godot-mono)"
  else
    log_warn "godot-mono cask is installed but 'godot-mono' is not on PATH yet — try restarting your shell."
  fi
}
