#!/usr/bin/env bash
# install.sh — entrypoint for the Shadowkiller "vibe coding" game-dev stack
# installer.
#
# Flags:
#   --skip-models   Skip the SDXL checkpoint download (~7 GB).
#   --skip-3d       Skip TripoSR image-to-3D install.
#   --skip-audio    Skip Stable Audio 3 Small install.
#   --yes           Auto-answer "yes" to all confirmation prompts.
#   --help          Show this help and exit.
#
# Env overrides (never hardcode $HOME):
#   COMFYUI_DIR      Default: ${HOME}/ComfyUI
#   TRIPOSR_DIR      Default: ${HOME}/TripoSR
#   STABLE_AUDIO_DIR Default: ${HOME}/stable-audio-3
#   MODELS_DIR       Default: ${COMFYUI_DIR}/models
#   MCP_CACHE_DIR    Default: ${HOME}/.cache/shadowkiller/godot-ai
#   PROJECT_DIR      Default: $(pwd) — where .vscode/, .github/, addons/ go
#   COMFYUI_PYTHON   Default: python3.12
#
# Any failed step aborts the whole run with a clear error (set -euo pipefail + die).

set -euo pipefail

SCRIPT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCRIPT_DIR="${SCRIPT_ROOT}/scripts"
export SCRIPT_DIR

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
  --skip-3d        Skip TripoSR image-to-3D install.
  --skip-audio     Skip Stable Audio 3 Small install.
  --yes            Auto-confirm every Y/N prompt.
  --help, -h       Show this help and exit.

Environment overrides:
  COMFYUI_DIR      Where to clone ComfyUI. Default: \${HOME}/ComfyUI
  TRIPOSR_DIR      Where to clone TripoSR. Default: \${HOME}/TripoSR
  STABLE_AUDIO_DIR Where to clone stable-audio-3. Default: \${HOME}/stable-audio-3
  MODELS_DIR       Where ComfyUI looks for model files. Default: \${COMFYUI_DIR}/models
  MCP_CACHE_DIR    Where to cache the hi-godot/godot-ai clone. Default: \${HOME}/.cache/shadowkiller/godot-ai
  PROJECT_DIR      Where the project files (.vscode/, .github/, addons/, project.godot) are written. Default: \$(pwd)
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
  log_info "--skip-3d set: TripoSR image-to-3D install will be skipped."
fi
if [[ "${SKIP_AUDIO}" == "1" ]]; then
  log_info "--skip-audio set: Stable Audio 3 Small install will be skipped."
fi
if [[ "${YES_FLAG}" == "1" ]]; then
  log_info "--yes set: all confirmation prompts auto-accepted."
fi

detect_platform
dispatch_install
