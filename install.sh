#!/usr/bin/env bash
# install.sh — entrypoint for the Shadowkiller "vibe coding" game-dev stack
# installer.
#
# If someone accidentally runs this with `zsh install.sh`, re-exec with bash.
if [ -n "$ZSH_VERSION" ]; then
  exec bash "$0" "$@"
fi
#
# Flags:
#   --skip-models   Skip the SDXL checkpoint download (~7 GB).
#   --skip-3d       Skip SF3D (Stable Fast 3D) image-to-3D install.
#   --skip-audio    Skip Stable Audio 3 Small install.
#   --yes           Auto-answer "yes" to all confirmation prompts.
#   --help          Show this help and exit.
#
# Env overrides (never hardcode $HOME — everything defaults to project-local):
#   PROJECT_DIR      Default: $(pwd) — base for all project files AND tools
#   COMFYUI_DIR      Default: ${PROJECT_DIR}/tools/ComfyUI
#   SF3D_DIR         Default: ${PROJECT_DIR}/tools/stable-fast-3d
#   STABLE_AUDIO_DIR Default: ${PROJECT_DIR}/tools/stable-audio-3
#   MODELS_DIR       Default: ${COMFYUI_DIR}/models
#   MCP_CACHE_DIR    Default: ${PROJECT_DIR}/tools/.cache/godot-ai
#   COMFYUI_PYTHON   Default: python3.12
#
# Any failed step aborts the whole run with a clear error (set -euo pipefail + die).

set -euo pipefail

SCRIPT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCRIPT_DIR="${SCRIPT_ROOT}/scripts"
: "${PROJECT_DIR:=${SCRIPT_ROOT}}"
export SCRIPT_DIR PROJECT_DIR

SKIP_MODELS=0
SKIP_3D=0
SKIP_AUDIO=0
YES_FLAG=0
export SKIP_MODELS SKIP_3D SKIP_AUDIO YES_FLAG

usage() {
  cat <<USAGE
Shadowkiller installer — open-source vibe-coding game-dev stack for macOS.

Usage: bash install.sh [flags]

Flags:
  --skip-models    Skip the SDXL checkpoint download (~7 GB).
  --skip-3d        Skip SF3D (Stable Fast 3D) image-to-3D install.
  --skip-audio     Skip Stable Audio 3 Small install.
  --yes            Auto-confirm every Y/N prompt.
  --help, -h       Show this help and exit.

Environment overrides:
  PROJECT_DIR      Base for all project files AND tools. Default: \$(pwd)
  COMFYUI_DIR      Where to clone ComfyUI. Default: \${PROJECT_DIR}/tools/ComfyUI
  SF3D_DIR         Where to clone SF3D. Default: \${PROJECT_DIR}/tools/stable-fast-3d
  STABLE_AUDIO_DIR Where to clone stable-audio-3. Default: \${PROJECT_DIR}/tools/stable-audio-3
  MODELS_DIR       Where ComfyUI looks for model files. Default: \${COMFYUI_DIR}/models
  MCP_CACHE_DIR    Where to cache the hi-godot/godot-ai clone. Default: \${PROJECT_DIR}/tools/.cache/godot-ai
  COMFYUI_PYTHON   Python interpreter for the ComfyUI venv. Default: python3.12

See README.md for the MCP-server comparison, citations, and the Windows-coming-soon roadmap.
USAGE
}

while (( $# > 0 )); do
  case "$1" in
    --skip-models) SKIP_MODELS=1 ;;
    --skip-3d)     SKIP_3D=1 ;;
    --skip-audio)  SKIP_AUDIO=1 ;;
    --yes|-y)      YES_FLAG=1 ;;
    --help|-h)     usage; exit 0 ;;
    *)
      echo "Unknown flag: $1" >&2
      usage >&2
      exit 2
      ;;
  esac
  shift
done

# shellcheck source=scripts/lib_log.sh
. "${SCRIPT_DIR}/lib_log.sh"
# shellcheck source=scripts/detect_platform.sh
. "${SCRIPT_DIR}/detect_platform.sh"

log_step "Shadowkiller installer"
if [[ "${SKIP_MODELS}" == "1" ]]; then
  log_info "--skip-models set: SDXL checkpoint download will be skipped."
fi
if [[ "${SKIP_3D}" == "1" ]]; then
  log_info "--skip-3d set: SF3D (Stable Fast 3D) image-to-3D install will be skipped."
fi
if [[ "${SKIP_AUDIO}" == "1" ]]; then
  log_info "--skip-audio set: Stable Audio 3 Small install will be skipped."
fi
if [[ "${YES_FLAG}" == "1" ]]; then
  log_info "--yes set: all confirmation prompts auto-accepted."
fi

detect_platform
dispatch_install
