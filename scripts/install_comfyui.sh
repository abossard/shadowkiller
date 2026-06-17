#!/usr/bin/env bash
# install_comfyui.sh — install ComfyUI on macOS with the ComfyUI Manager.
# Research-verified steps:
#   - Repo: github.com/Comfy-Org/ComfyUI (old comfyanonymous/ComfyUI 301-redirects)
#   - Python 3.12 recommended
#   - PyTorch stable from PyPI includes MPS since 2.x — no special wheel index
#   - Manager via legacy `git clone` into custom_nodes

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
  echo "install_comfyui.sh is a library; source it from install_macos.sh." >&2
  exit 2
fi

: "${COMFYUI_DIR:=${PROJECT_DIR:-.}/tools/ComfyUI}"
: "${COMFYUI_PYTHON:=python3.12}"

COMFYUI_REPO_URL="https://github.com/Comfy-Org/ComfyUI.git"
COMFYUI_MANAGER_REPO_URL="https://github.com/Comfy-Org/ComfyUI-Manager.git"

install_comfyui_prereqs() {
  if ! xcode-select -p >/dev/null 2>&1; then
    log_warn "Xcode Command Line Tools are not installed. Some pip packages will fail to build."
    if confirm "Install Xcode Command Line Tools (this opens a GUI installer prompt)?"; then
      xcode-select --install \
        || log_warn "xcode-select --install returned non-zero (may already be in progress)"
    fi
  fi

  if have_formula python@3.12; then
    log_skip "python@3.12 formula already installed"
  else
    log_info "brew install python@3.12"
    brew install python@3.12 \
      || die "install_comfyui_prereqs (brew install python@3.12 failed)"
  fi

  if have git; then
    log_skip "git already installed"
  else
    log_info "brew install git"
    brew install git \
      || die "install_comfyui_prereqs (brew install git failed)"
  fi
}

install_comfyui_clone() {
  if [[ -d "${COMFYUI_DIR}/.git" ]]; then
    log_skip "ComfyUI already cloned at ${COMFYUI_DIR}"
    return 0
  fi
  mkdir -p "$(dirname "${COMFYUI_DIR}")" \
    || die "install_comfyui_clone (mkdir parent failed)"
  log_info "git clone ComfyUI → ${COMFYUI_DIR}"
  git clone --depth 1 "${COMFYUI_REPO_URL}" "${COMFYUI_DIR}" \
    || die "install_comfyui_clone (git clone failed)"
}

install_comfyui_venv() {
  local venv="${COMFYUI_DIR}/venv"
  if [[ -d "${venv}" ]] && [[ -x "${venv}/bin/python" ]]; then
    log_skip "Python venv already exists at ${venv}"
    return 0
  fi

  if ! have "${COMFYUI_PYTHON}"; then
    log_warn "${COMFYUI_PYTHON} not on PATH yet. Try: brew link python@3.12 --force"
    log_warn "Or restart your shell so brew's keg-only python is reachable."
    die "install_comfyui_venv (${COMFYUI_PYTHON} not found)"
  fi

  log_info "create venv at ${venv} using ${COMFYUI_PYTHON}"
  "${COMFYUI_PYTHON}" -m venv "${venv}" \
    || die "install_comfyui_venv (venv creation failed)"
}

install_comfyui_pip() {
  local venv="${COMFYUI_DIR}/venv"
  local pip="${venv}/bin/pip"

  if [[ ! -x "${pip}" ]]; then
    die "install_comfyui_pip (venv missing — run install_comfyui_venv first)"
  fi

  if "${venv}/bin/python" -c "import torch" >/dev/null 2>&1 && \
     [[ -f "${COMFYUI_DIR}/.shadowkiller_pip_done" ]]; then
    log_skip "PyTorch and ComfyUI requirements already installed in venv"
    return 0
  fi

  if ! confirm "Install PyTorch + ComfyUI requirements (~2 GB) into the ComfyUI venv?"; then
    log_warn "Skipped PyTorch install. ComfyUI will not start without it."
    return 0
  fi

  log_info "upgrade pip inside venv"
  "${pip}" install --upgrade pip wheel \
    || die "install_comfyui_pip (pip upgrade failed)"

  log_info "pip install PyTorch stable (MPS built-in)"
  "${pip}" install torch torchvision torchaudio \
    || die "install_comfyui_pip (torch stable install failed)"

  if [[ -f "${COMFYUI_DIR}/requirements.txt" ]]; then
    log_info "pip install -r ComfyUI/requirements.txt"
    "${pip}" install -r "${COMFYUI_DIR}/requirements.txt" \
      || die "install_comfyui_pip (requirements.txt install failed)"
  fi

  # Marker so the idempotency check above is fast on rerun.
  touch "${COMFYUI_DIR}/.shadowkiller_pip_done"
}

install_comfyui_manager() {
  local mgr_dir="${COMFYUI_DIR}/custom_nodes/comfyui-manager"

  if [[ -d "${mgr_dir}/.git" ]]; then
    log_skip "ComfyUI Manager already cloned at ${mgr_dir}"
    return 0
  fi
  mkdir -p "${COMFYUI_DIR}/custom_nodes" \
    || die "install_comfyui_manager (mkdir custom_nodes failed)"
  log_info "git clone ComfyUI-Manager → ${mgr_dir}"
  git clone --depth 1 "${COMFYUI_MANAGER_REPO_URL}" "${mgr_dir}" \
    || die "install_comfyui_manager (git clone failed)"
}

install_comfyui() {
  log_step "ComfyUI + PyTorch (MPS) + ComfyUI Manager"
  install_comfyui_prereqs
  install_comfyui_clone
  install_comfyui_venv
  install_comfyui_pip
  install_comfyui_manager
}
