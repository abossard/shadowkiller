#!/usr/bin/env bash
# install_macos.sh — macOS orchestrator.

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
  echo "install_macos.sh is a library; source it from install.sh." >&2
  exit 2
fi

# shellcheck source=install_brew.sh
. "${SCRIPT_DIR}/install_brew.sh"
# shellcheck source=install_godot.sh
. "${SCRIPT_DIR}/install_godot.sh"
# shellcheck source=install_vscode.sh
. "${SCRIPT_DIR}/install_vscode.sh"
# shellcheck source=install_mcp.sh
. "${SCRIPT_DIR}/install_mcp.sh"
# shellcheck source=install_comfyui.sh
. "${SCRIPT_DIR}/install_comfyui.sh"
# shellcheck source=download_models.sh
. "${SCRIPT_DIR}/download_models.sh"
# shellcheck source=install_sf3d.sh
. "${SCRIPT_DIR}/install_sf3d.sh"
# shellcheck source=install_stable_audio.sh
. "${SCRIPT_DIR}/install_stable_audio.sh"
# shellcheck source=write_configs.sh
. "${SCRIPT_DIR}/write_configs.sh"

warn_macos_version() {
  local v major
  v="$(sw_vers -productVersion 2>/dev/null || echo "unknown")"
  major="${v%%.*}"
  if [[ "${major}" =~ ^[0-9]+$ ]] && (( major < 14 )); then
    log_warn "macOS ${v} detected. ComfyUI's MPS backend requires macOS 14.0 (Sonoma) or newer for best results."
  else
    log_info "macOS ${v} — MPS-ready."
  fi
}

install_macos() {
  log_step "macOS installer (arch=${ARCH})"
  if [[ "${ARCH}" == "x86_64" ]]; then
    log_warn "Intel Mac detected. The stack works, but ML steps are CPU-only (no MPS) and will be slow."
  fi
  warn_macos_version

  install_brew
  install_godot
  install_vscode
  install_mcp        # writes .vscode/mcp.json and clones the Godot AI addon
  install_comfyui    # clone, venv, torch, requirements, manager
  download_sdxl      # respects --skip-models and prompts for confirmation
  install_sf3d       # default SF3D image-to-3D helper with dedicated venv
  install_stable_audio # MLX-native Stable Audio 3 Small helper
  write_configs      # .github/copilot-instructions.md, project.godot

  log_step "Verification"
  bash "${SCRIPT_DIR}/doctor.sh" || log_warn "Doctor reported issues — see output above."

  log_step "Done"
  log_ok "Installation complete. Read README.md for next steps."
  log_warn "Manual steps still required:"
  log_warn "  1. Sign in to GitHub Copilot in VS Code (Cmd+Shift+P → 'GitHub Copilot: Sign In')."
  log_warn "  2. Open project.godot once in Godot to generate .csproj/.sln (only needed if you use C#)."
  log_warn "  3. Enable the 'Godot AI' plugin in Project → Project Settings → Plugins."
  log_warn "  4. macOS may ask for Accessibility / Screen Recording permission the first time the Godot AI plugin runs."
}
