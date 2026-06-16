#!/usr/bin/env bash
# lib_log.sh — shared logging and prompt helpers.
# This file is meant to be SOURCED, not executed.

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
  echo "lib_log.sh is a library; source it, do not execute it." >&2
  exit 2
fi

# -------- Color setup (TTY-aware; degrades silently when piped) ----------
if [[ -t 1 ]] && command -v tput >/dev/null 2>&1 && [[ "${TERM:-dumb}" != "dumb" ]]; then
  LOG_BOLD="$(tput bold 2>/dev/null || true)"
  LOG_DIM="$(tput dim 2>/dev/null || true)"
  LOG_RED="$(tput setaf 1 2>/dev/null || true)"
  LOG_GREEN="$(tput setaf 2 2>/dev/null || true)"
  LOG_YELLOW="$(tput setaf 3 2>/dev/null || true)"
  LOG_BLUE="$(tput setaf 4 2>/dev/null || true)"
  LOG_CYAN="$(tput setaf 6 2>/dev/null || true)"
  LOG_RESET="$(tput sgr0 2>/dev/null || true)"
else
  LOG_BOLD=""; LOG_DIM=""; LOG_RED=""; LOG_GREEN=""; LOG_YELLOW=""; LOG_BLUE=""; LOG_CYAN=""; LOG_RESET=""
fi

# -------- Log helpers ----------
log_step() { printf '%s==>%s %s%s%s\n' "$LOG_BOLD$LOG_BLUE" "$LOG_RESET" "$LOG_BOLD" "$*" "$LOG_RESET"; }
log_info() { printf '%s[info]%s %s\n' "$LOG_CYAN" "$LOG_RESET" "$*"; }
log_skip() { printf '%s[skip]%s %s\n' "$LOG_DIM" "$LOG_RESET" "$*"; }
log_warn() { printf '%s[warn]%s %s\n' "$LOG_YELLOW" "$LOG_RESET" "$*" >&2; }
log_err()  { printf '%s[err]%s  %s\n' "$LOG_RED" "$LOG_RESET" "$*" >&2; }
log_ok()   { printf '%s[ok]%s   %s\n' "$LOG_GREEN" "$LOG_RESET" "$*"; }

# -------- confirm ----------
# Y/N prompt. Defaults to N (safer). Honors --yes via the global YES_FLAG.
# Returns 0 on yes, 1 on no.
# If stdin is not a TTY and --yes is not set, refuses rather than hang.
confirm() {
  local prompt="${1:-Continue?}"
  if [[ "${YES_FLAG:-0}" == "1" ]]; then
    log_info "${prompt} [auto-yes via --yes]"
    return 0
  fi
  if [[ ! -t 0 ]]; then
    log_warn "${prompt} — no TTY available, refusing. Re-run with --yes to accept."
    return 1
  fi
  local ans
  read -r -p "${prompt} [y/N] " ans
  case "$ans" in
    y|Y|yes|YES) return 0 ;;
    *)           return 1 ;;
  esac
}

# -------- die ----------
# Print a clear error pointing at the failing step, then exit non-zero.
die() {
  log_err "FAILED step: $*"
  exit 1
}

# -------- have ----------
# Returns 0 if the named command exists on PATH.
have() { command -v "$1" >/dev/null 2>&1; }

# Brew-specific presence checks.
# Note: read brew output into a variable (avoid `brew list | grep -q` which
# returns SIGPIPE/141 under `set -o pipefail` because grep -q closes the pipe
# while brew is still writing).
have_cask() {
  have brew || return 1
  local list; list="$(brew list --cask 2>/dev/null)"
  grep -qx "$1" <<<"$list"
}
have_formula() {
  have brew || return 1
  local list; list="$(brew list --formula 2>/dev/null)"
  grep -qx "$1" <<<"$list"
}

# Returns 0 if the given VS Code extension ID is installed — either via the
# marketplace (shows up in `code --list-extensions`) or bundled in the app
# (lives under <app>/Contents/Resources/app/extensions/<short-name>).
# The bundled fallback matters for VS Code 1.124+ where GitHub Copilot ships
# built-in.
have_extension() {
  have code || return 1
  local list; list="$(code --list-extensions 2>/dev/null)"
  if grep -qix "$1" <<<"$list"; then
    return 0
  fi
  local short="${1##*.}"           # e.g. GitHub.copilot → copilot
  local short_lc; short_lc="$(printf '%s' "$short" | tr '[:upper:]' '[:lower:]')"
  for app_dir in \
      "/Applications/Visual Studio Code.app" \
      "/Applications/Visual Studio Code - Insiders.app" \
      "${HOME}/Applications/Visual Studio Code.app"; do
    local ext_root="${app_dir}/Contents/Resources/app/extensions"
    [[ -d "${ext_root}/${short_lc}" ]] && return 0
  done
  return 1
}
