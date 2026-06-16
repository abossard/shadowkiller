#!/usr/bin/env bash
# install_windows.sh — Windows stub.
# Intentionally not implemented. When Windows support arrives, mirror the
# install_macos.sh structure here (choco/winget instead of brew, etc.).

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
  echo "install_windows.sh is a library; source it from install.sh." >&2
  exit 2
fi

install_windows() {
  log_err "Windows support: coming soon — not yet implemented."
  log_err "See the 'Windows support: coming soon' section in README.md for the planned approach."
  log_err "Today this installer targets macOS only (Apple Silicon primary, Intel best-effort)."
  exit 1
}
