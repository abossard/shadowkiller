#!/usr/bin/env bash
# detect_platform.sh — OS + architecture detection and OS-routing.
# Sourced by install.sh. Sets two globals: PLATFORM and ARCH.

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
  echo "detect_platform.sh is a library; source it from install.sh." >&2
  exit 2
fi

# detect_platform: prints "[detect] platform=<os> arch=<arch>" and sets the
# globals PLATFORM and ARCH. Recognized values:
#   PLATFORM = darwin | linux | windows | unknown
#   ARCH     = arm64  | x86_64 | unknown
# We honor both OSTYPE (Bash convention) and `uname -s` for robustness.
detect_platform() {
  local os arch
  case "${OSTYPE:-}" in
    darwin*)  os="darwin"  ;;
    linux*)   os="linux"   ;;
    msys*|cygwin*|win32*) os="windows" ;;
    *)
      case "$(uname -s 2>/dev/null)" in
        Darwin) os="darwin"  ;;
        Linux)  os="linux"   ;;
        MINGW*|MSYS*|CYGWIN*) os="windows" ;;
        *) os="unknown" ;;
      esac
      ;;
  esac

  case "$(uname -m 2>/dev/null)" in
    arm64|aarch64) arch="arm64" ;;
    x86_64|amd64)  arch="x86_64" ;;
    *) arch="unknown" ;;
  esac

  PLATFORM="$os"
  ARCH="$arch"
  printf '[detect] platform=%s arch=%s\n' "$PLATFORM" "$ARCH"
}

# dispatch_install: routes to the per-OS installer based on PLATFORM.
dispatch_install() {
  case "$PLATFORM" in
    darwin)
      # shellcheck source=install_macos.sh
      . "${SCRIPT_DIR}/install_macos.sh"
      install_macos
      ;;
    windows)
      # shellcheck source=install_windows.sh
      . "${SCRIPT_DIR}/install_windows.sh"
      install_windows
      ;;
    linux)
      log_err "Linux is not yet a target. The current installer is macOS-only."
      log_err "Windows support: coming soon — see README.md § 'Windows support: coming soon'."
      log_err "Linux support is not on the roadmap yet; open an issue if you need it."
      exit 1
      ;;
    *)
      log_err "Unknown platform: PLATFORM=${PLATFORM} OSTYPE=${OSTYPE:-unset} uname=$(uname -s 2>/dev/null)"
      log_err "Windows support: coming soon — see README.md § 'Windows support: coming soon'."
      exit 1
      ;;
  esac
}
