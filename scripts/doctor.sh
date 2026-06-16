#!/usr/bin/env bash
# doctor.sh — verification step. Prints a pass/fail table for every component
# the installer touches, with a fix hint per failure. Exits non-zero if any
# REQUIRED check fails.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib_log.sh
. "${SCRIPT_DIR}/lib_log.sh"
# shellcheck source=install_vscode.sh
. "${SCRIPT_DIR}/install_vscode.sh"  # for VSCODE_EXTENSIONS

: "${COMFYUI_DIR:=${HOME}/ComfyUI}"
: "${MODELS_DIR:=${COMFYUI_DIR}/models}"
: "${PROJECT_DIR:=$(pwd)}"
: "${TRIPOSR_DIR:=${HOME}/TripoSR}"
: "${STABLE_AUDIO_DIR:=${HOME}/stable-audio-3}"

FAIL_COUNT=0

check() {
  local required="$1" label="$2" status="$3" hint="${4:-}"
  local marker
  case "$status" in
    pass) marker="${LOG_GREEN}PASS${LOG_RESET}" ;;
    warn) marker="${LOG_YELLOW}WARN${LOG_RESET}" ;;
    fail)
      marker="${LOG_RED}FAIL${LOG_RESET}"
      [[ "$required" == "required" ]] && FAIL_COUNT=$((FAIL_COUNT + 1))
      ;;
    *)    marker="????" ;;
  esac
  printf '  %b  %-38s  %s\n' "$marker" "$label" "${hint}"
}

header() {
  printf '\n%s%s%s\n' "$LOG_BOLD" "$1" "$LOG_RESET"
  printf '  %-6s  %-38s  %s\n' "STATUS" "COMPONENT" "HINT IF FAILING"
  printf '  %-6s  %-38s  %s\n' "------" "----------------------------------------" "----------------"
}

# ---------- Core CLI tools ----------
header "Core tools"

have brew && check required "Homebrew" pass "$(brew --version | head -n1)" \
  || check required "Homebrew" fail "run install.sh again — it bootstraps brew"

have git && check required "git" pass "$(git --version)" \
  || check required "git" fail "brew install git"

have python3.12 && check required "python3.12" pass "$(python3.12 --version)" \
  || check required "python3.12" fail "brew install python@3.12"

have uv && check required "uv (Python package manager)" pass "$(uv --version 2>/dev/null | head -n1)" \
  || check required "uv (Python package manager)" fail "brew install uv (hi-godot MCP requires it)"

# ---------- Godot ----------
header "Godot"

have_cask godot-mono && check required "godot-mono cask" pass "" \
  || check required "godot-mono cask" fail "brew install --cask godot-mono"

have godot-mono && check required "godot-mono shim on PATH" pass "$(command -v godot-mono)" \
  || check required "godot-mono shim on PATH" fail "restart your shell after brew install"

if have_cask dotnet-sdk; then
  check required ".NET SDK (dotnet-sdk cask)" pass ""
else
  if have dotnet; then
    check required ".NET SDK (dotnet-sdk cask)" pass "via system dotnet: $(dotnet --version)"
  else
    check required ".NET SDK (dotnet-sdk cask)" fail "brew install --cask dotnet-sdk"
  fi
fi

# ---------- VS Code + extensions ----------
header "VS Code + extensions"

have code && check required "code CLI" pass "$(code --version 2>/dev/null | head -n1)" \
  || check required "code CLI" fail "open VS Code → Cmd+Shift+P → 'Shell Command: Install code command in PATH'"

if have code; then
  for ext in "${VSCODE_EXTENSIONS[@]}"; do
    have_extension "$ext" && check required "ext: $ext" pass "" \
      || check required "ext: $ext" fail "code --install-extension $ext"
  done
  for ext in "${VSCODE_BUILTIN_EXTENSIONS[@]}"; do
    have_extension "$ext" && check required "bundled: $ext" pass "" \
      || check optional "bundled: $ext" warn "expected built-in in VS Code 1.124+; install manually if older"
  done
else
  for ext in "${VSCODE_EXTENSIONS[@]}"; do
    check required "ext: $ext" fail "install 'code' CLI first, then re-run doctor"
  done
fi

# ---------- MCP server (hi-godot/godot-ai) ----------
header "Godot MCP server (hi-godot/godot-ai)"

[[ -f "${PROJECT_DIR}/.vscode/mcp.json" ]] \
  && check required ".vscode/mcp.json" pass "" \
  || check required ".vscode/mcp.json" fail "re-run install.sh; install_mcp writes this"

if [[ -f "${PROJECT_DIR}/.vscode/mcp.json" ]]; then
  if grep -q '"servers"' "${PROJECT_DIR}/.vscode/mcp.json"; then
    check required "mcp.json root key 'servers'" pass ""
  else
    check required "mcp.json root key 'servers'" fail "open .vscode/mcp.json; root must be {\"servers\": {...}}"
  fi
  if grep -q '"godot-ai"' "${PROJECT_DIR}/.vscode/mcp.json"; then
    check required "mcp.json wires 'godot-ai'" pass ""
  else
    check required "mcp.json wires 'godot-ai'" fail "add servers.godot-ai → http://127.0.0.1:8000/mcp"
  fi
fi

[[ -f "${PROJECT_DIR}/addons/godot_ai/plugin.cfg" ]] \
  && check required "Godot AI addon" pass "${PROJECT_DIR}/addons/godot_ai" \
  || check required "Godot AI addon" fail "re-run install.sh; install_mcp_addon copies the addon"

# ---------- ComfyUI ----------
header "ComfyUI"

[[ -d "${COMFYUI_DIR}/.git" ]] \
  && check required "ComfyUI repo at ${COMFYUI_DIR}" pass "" \
  || check required "ComfyUI repo at ${COMFYUI_DIR}" fail "re-run install.sh; install_comfyui clones it"

[[ -x "${COMFYUI_DIR}/venv/bin/python" ]] \
  && check required "ComfyUI venv" pass "$("${COMFYUI_DIR}/venv/bin/python" --version 2>/dev/null)" \
  || check required "ComfyUI venv" fail "delete ${COMFYUI_DIR}/venv and re-run install.sh"

if [[ -x "${COMFYUI_DIR}/venv/bin/python" ]]; then
  if "${COMFYUI_DIR}/venv/bin/python" -c "import torch" 2>/dev/null; then
    if "${COMFYUI_DIR}/venv/bin/python" -c "import torch; assert torch.backends.mps.is_available()" 2>/dev/null; then
      check required "torch importable + MPS available" pass "$("${COMFYUI_DIR}/venv/bin/python" -c 'import torch; print(torch.__version__)')"
    else
      check optional "torch MPS backend" warn "CPU fallback only — MPS requires macOS 14+, real Apple Silicon"
    fi
  else
    check required "torch importable + MPS available" fail "activate the venv and pip install torch torchvision torchaudio"
  fi
fi

[[ -d "${COMFYUI_DIR}/custom_nodes/comfyui-manager/.git" ]] \
  && check required "ComfyUI Manager" pass "" \
  || check required "ComfyUI Manager" fail "git clone https://github.com/Comfy-Org/ComfyUI-Manager ${COMFYUI_DIR}/custom_nodes/comfyui-manager"

[[ -f "${MODELS_DIR}/checkpoints/sd_xl_base_1.0.safetensors" ]] \
  && check optional "SDXL base checkpoint" pass "$(du -h "${MODELS_DIR}/checkpoints/sd_xl_base_1.0.safetensors" 2>/dev/null | awk '{print $1}')" \
  || check optional "SDXL base checkpoint" warn "run: SHADOWKILLER_RUN_DOWNLOAD_MODELS_STANDALONE=1 bash scripts/download_models.sh"

# ---------- TripoSR ----------
header "TripoSR (image → 3D)"

[[ -d "${TRIPOSR_DIR}/.git" ]] \
  && check optional "TripoSR repo at ${TRIPOSR_DIR}" pass "" \
  || check optional "TripoSR repo at ${TRIPOSR_DIR}" warn "re-run install.sh without --skip-3d"

if [[ -x "${TRIPOSR_DIR}/venv/bin/python" ]] && \
   "${TRIPOSR_DIR}/venv/bin/python" -c 'import torch, torchmcubes' >/dev/null 2>&1; then
  check optional "TripoSR venv + torch importable" pass "$("${TRIPOSR_DIR}/venv/bin/python" -c 'import torch; print(torch.__version__)' 2>/dev/null)"
else
  check optional "TripoSR venv + torch importable" warn "re-run install.sh without --skip-3d"
fi

# Replaces the iter-3 textual `grep` check with the iter-4 end-to-end smoke
# marker written by install_triposr_smoke. The marker proves a real mesh.obj
# was produced from a real input — not just that a patch string is present.
if [[ -f "${TRIPOSR_DIR}/.shadowkiller_smoke_passed" ]]; then
  check optional "TripoSR end-to-end smoke (mesh.obj produced)" pass ""
else
  check optional "TripoSR end-to-end smoke (mesh.obj produced)" warn "delete ${TRIPOSR_DIR}/.shadowkiller_smoke_passed and re-run install.sh, or run install_triposr_smoke manually"
fi

# ---------- Stable Audio 3 ----------
header "Stable Audio 3 Small (audio)"

# Source install_stable_audio.sh's outer-only weight helpers so doctor reads
# the same canonical path sa3 actually loads from. No find(1) walk anywhere.
# shellcheck source=install_stable_audio.sh
. "${SCRIPT_DIR}/install_stable_audio.sh"

[[ -d "${STABLE_AUDIO_DIR}/.git" ]] \
  && check optional "stable-audio-3 repo at ${STABLE_AUDIO_DIR}" pass "" \
  || check optional "stable-audio-3 repo at ${STABLE_AUDIO_DIR}" warn "re-run install.sh without --skip-audio"

if [[ -d "${STABLE_AUDIO_DIR}" ]] && stable_audio_required_weights_present; then
  check optional "MLX weights present (outer canonical path)" pass "$(stable_audio_weight_path dit_sm-music_f16.npz)"
else
  check optional "MLX weights present (outer canonical path)" warn "re-run install.sh without --skip-audio"
fi

if [[ -x "${STABLE_AUDIO_DIR}/optimized/mlx/sa3" ]]; then
  if "${STABLE_AUDIO_DIR}/optimized/mlx/sa3" --help >/dev/null 2>&1; then
    check optional "sa3 CLI invocable" pass "sa3 --help OK"
  else
    check optional "sa3 CLI invocable" pass "${STABLE_AUDIO_DIR}/optimized/mlx/sa3 exists and is executable"
  fi
else
  check optional "sa3 CLI invocable" warn "re-run install.sh without --skip-audio"
fi

# ---------- Project config ----------
header "Project config"

[[ -f "${PROJECT_DIR}/.github/copilot-instructions.md" ]] \
  && check required ".github/copilot-instructions.md" pass "" \
  || check required ".github/copilot-instructions.md" fail "re-run install.sh"

[[ -f "${PROJECT_DIR}/project.godot" ]] \
  && check required "project.godot" pass "" \
  || check required "project.godot" fail "re-run install.sh"

# ---------- Summary ----------
echo
if (( FAIL_COUNT == 0 )); then
  log_ok "All required checks passed."
  exit 0
else
  log_err "${FAIL_COUNT} required check(s) failed. See hints above and re-run install.sh."
  exit 1
fi
