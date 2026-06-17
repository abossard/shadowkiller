#!/usr/bin/env bash
# download_models.sh — download the SDXL base checkpoint into ComfyUI.
# Research-verified URL + size (HuggingFace, 2026-06-15):
#   File: sd_xl_base_1.0.safetensors
#   Size: 6.94 GB
#   License: CreativeML Open RAIL++-M (commercial use allowed)

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
  echo "download_models.sh is a library; source it from install_macos.sh." >&2
  exit 2
fi

: "${COMFYUI_DIR:=${PROJECT_DIR:-.}/tools/ComfyUI}"
: "${MODELS_DIR:=${COMFYUI_DIR}/models}"

SDXL_URL="https://huggingface.co/stabilityai/stable-diffusion-xl-base-1.0/resolve/main/sd_xl_base_1.0.safetensors"
SDXL_FILE="sd_xl_base_1.0.safetensors"
SDXL_SIZE_HUMAN="6.94 GB"

download_sdxl() {
  log_step "SDXL base checkpoint"

  if [[ "${SKIP_MODELS:-0}" == "1" ]]; then
    log_skip "SDXL download skipped (--skip-models)"
    return 0
  fi

  local dest_dir="${MODELS_DIR}/checkpoints"
  local dest="${dest_dir}/${SDXL_FILE}"

  if [[ -f "${dest}" ]] && [[ -s "${dest}" ]]; then
    log_skip "SDXL checkpoint already present: ${dest}"
    return 0
  fi

  log_warn "About to download ${SDXL_FILE} (~${SDXL_SIZE_HUMAN}) from HuggingFace."
  log_warn "License: CreativeML Open RAIL++-M (commercial use allowed; content restrictions apply)."
  log_warn "Source: ${SDXL_URL}"
  if ! confirm "Proceed with download?"; then
    log_warn "Skipped SDXL download. Run later: SHADOWKILLER_RUN_DOWNLOAD_MODELS_STANDALONE=1 bash scripts/download_models.sh"
    return 0
  fi

  mkdir -p "${dest_dir}" \
    || die "download_sdxl (mkdir failed)"

  log_info "curl download SDXL → ${dest}"
  curl -L --fail --retry 3 -C - -o "${dest}" "${SDXL_URL}" \
    || die "download_sdxl (curl failed)"

  log_ok "Downloaded ${SDXL_FILE} → ${dest}"
}

# Standalone entrypoint for "I skipped models earlier, give them to me now".
if [[ "${SHADOWKILLER_RUN_DOWNLOAD_MODELS_STANDALONE:-0}" == "1" ]]; then
  SCRIPT_DIR_SELF="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  # shellcheck source=lib_log.sh
  . "${SCRIPT_DIR_SELF}/lib_log.sh"
  download_sdxl
fi
