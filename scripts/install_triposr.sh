#!/usr/bin/env bash
# install_triposr.sh — install TripoSR image-to-3D on macOS.

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
  echo "install_triposr.sh is a library; source it from install_macos.sh." >&2
  exit 2
fi

: "${TRIPOSR_DIR:=${HOME}/TripoSR}"
: "${COMFYUI_PYTHON:=python3.12}"

TRIPOSR_REPO_URL="https://github.com/VAST-AI-Research/TripoSR.git"

install_triposr_clone() {
  if [[ -d "${TRIPOSR_DIR}/.git" ]]; then
    log_skip "TripoSR already cloned at ${TRIPOSR_DIR}"
    return 0
  fi

  mkdir -p "$(dirname "${TRIPOSR_DIR}")" \
    || die "install_triposr_clone (mkdir parent failed)"
  log_info "git clone TripoSR → ${TRIPOSR_DIR}"
  git clone --depth 1 "${TRIPOSR_REPO_URL}" "${TRIPOSR_DIR}" \
    || die "install_triposr_clone (git clone failed)"
}

install_triposr_venv() {
  local venv="${TRIPOSR_DIR}/venv"
  if [[ -d "${venv}" ]] && [[ -x "${venv}/bin/python" ]]; then
    log_skip "TripoSR Python venv already exists at ${venv}"
    return 0
  fi

  if ! have "${COMFYUI_PYTHON}"; then
    log_warn "${COMFYUI_PYTHON} not on PATH yet. Try: brew link python@3.12 --force"
    log_warn "Or restart your shell so brew's keg-only python is reachable."
    die "install_triposr_venv (${COMFYUI_PYTHON} not found)"
  fi

  log_info "create TripoSR venv at ${venv} using ${COMFYUI_PYTHON}"
  "${COMFYUI_PYTHON}" -m venv "${venv}" \
    || die "install_triposr_venv (venv creation failed)"
}

install_triposr_pip() {
  local venv="${TRIPOSR_DIR}/venv"
  local pip="${venv}/bin/pip"
  local marker="${TRIPOSR_DIR}/.shadowkiller_pip_done"

  if [[ ! -x "${pip}" ]]; then
    die "install_triposr_pip (venv missing — run install_triposr_venv first)"
  fi

  if [[ -f "${marker}" ]] && \
     "${venv}/bin/python" -c 'import torch, torchmcubes, omegaconf, trimesh, rembg' >/dev/null 2>&1; then
    log_skip "TripoSR Python dependencies already installed in venv"
    return 0
  fi

  log_info "upgrade pip/wheel/setuptools inside TripoSR venv"
  "${pip}" install --upgrade pip wheel setuptools \
    || die "install_triposr_pip (pip upgrade failed)"

  log_info "pip install TripoSR PyTorch stable (MPS built-in)"
  "${pip}" install torch torchvision torchaudio \
    || die "install_triposr_pip (torch stable install failed)"

  log_info "pip install torchmcubes from GitHub"
  "${pip}" install git+https://github.com/tatsy/torchmcubes.git \
    || die "install_triposr_pip (torchmcubes install failed)"

  log_info "pip install TripoSR pinned runtime dependencies"
  CMAKE_POLICY_VERSION_MINIMUM=3.5 "${pip}" install omegaconf==2.3.0 Pillow==10.1.0 einops==0.7.0 transformers==4.45.0 trimesh==4.0.5 rembg huggingface-hub "imageio[ffmpeg]" xatlas==0.0.9 moderngl==5.10.0 \
    || die "install_triposr_pip (runtime dependencies install failed)"

  log_info "pip install onnxruntime for rembg import"
  "${pip}" install onnxruntime \
    || die "install_triposr_pip (onnxruntime install failed)"

  touch "${marker}" \
    || die "install_triposr_pip (touch marker failed)"
}

install_triposr_mps_patch() {
  local run_py="${TRIPOSR_DIR}/run.py"
  local iso_py="${TRIPOSR_DIR}/tsr/models/isosurface.py"
  local fallback_count

  if [[ ! -f "${run_py}" ]]; then
    die "install_triposr_mps_patch (${run_py} missing)"
  fi
  if [[ ! -f "${iso_py}" ]]; then
    die "install_triposr_mps_patch (${iso_py} missing)"
  fi

  # Patch 1 — run.py device fallback: prefer MPS over CPU on macOS.
  if grep -q 'torch.backends.mps.is_available()' "${run_py}"; then
    log_skip "TripoSR run.py MPS patch already applied"
  else
    fallback_count="$(grep -c '^[[:space:]]*device = "cpu"$' "${run_py}" || true)"
    if [[ "${fallback_count}" != "1" ]]; then
      die "install_triposr_mps_patch (expected one device = \"cpu\" fallback in run.py; found ${fallback_count})"
    fi
    log_info "patch TripoSR run.py for MPS fallback"
    perl -i -pe 's/device = "cpu"$/device = "mps" if torch.backends.mps.is_available() else "cpu"/' "${run_py}" \
      || die "install_triposr_mps_patch (run.py perl patch failed)"
    grep -q 'torch.backends.mps.is_available()' "${run_py}" \
      || die "install_triposr_mps_patch (run.py patch verification failed)"
  fi

  # Patch 2 — isosurface.py: torchmcubes only accepts CPU tensors. Upstream
  # try/except catches AttributeError but not RuntimeError, so MPS tensors hit
  # `RuntimeError: vol must be a CPU tensor`. Always .cpu() before mc_func.
  if grep -q 'self.mc_func(level.detach().cpu(), 0.0)' "${iso_py}"; then
    log_skip "TripoSR isosurface.py CPU patch already applied"
  else
    if ! grep -q 'self.mc_func(level.detach(), 0.0)' "${iso_py}"; then
      die "install_triposr_mps_patch (expected 'self.mc_func(level.detach(), 0.0)' line in ${iso_py})"
    fi
    log_info "patch TripoSR isosurface.py to force CPU tensor for marching cubes"
    perl -i -pe 's/self\.mc_func\(level\.detach\(\), 0\.0\)/self.mc_func(level.detach().cpu(), 0.0)/' "${iso_py}" \
      || die "install_triposr_mps_patch (isosurface.py perl patch failed)"
    grep -q 'self.mc_func(level.detach().cpu(), 0.0)' "${iso_py}" \
      || die "install_triposr_mps_patch (isosurface.py patch verification failed)"
  fi
}

# install_triposr_smoke: run a real end-to-end smoke test (small image, low
# mc-resolution) to prove TripoSR can actually generate a mesh on this host.
# Writes a marker so doctor can fast-path subsequent checks. Re-runs whenever
# the marker is missing or any of the patched files changed.
install_triposr_smoke() {
  local venv="${TRIPOSR_DIR}/venv"
  local marker="${TRIPOSR_DIR}/.shadowkiller_smoke_passed"
  local sample
  sample="$(ls "${TRIPOSR_DIR}/examples/"*.png 2>/dev/null | head -n1 || true)"

  if [[ -f "${marker}" ]]; then
    log_skip "TripoSR end-to-end smoke already passed"
    return 0
  fi
  if [[ -z "${sample}" ]]; then
    log_warn "No example image under ${TRIPOSR_DIR}/examples/ — skipping smoke test."
    return 0
  fi

  local out; out="$(mktemp -d -t triposr-smoke-XXXX)"
  # TripoSR run.py only creates the per-image subdir inside the bg-removal
  # branch; with --no-remove-bg the `${out}/0/` dir is never made, so the
  # final mesh.obj write fails with FileNotFoundError. Pre-create it.
  mkdir -p "${out}/0" \
    || die "install_triposr_smoke (mkdir ${out}/0 failed)"
  log_info "TripoSR end-to-end smoke (${sample##*/}, mc-resolution=64) — first install only, ~30s"
  if "${venv}/bin/python" "${TRIPOSR_DIR}/run.py" \
        "${sample}" \
        --output-dir "${out}" \
        --mc-resolution 64 \
        --device mps \
        --no-remove-bg \
        >"${out}/smoke.log" 2>&1; then
    local mesh; mesh="$(find "${out}" -name 'mesh.obj' -print -quit)"
    if [[ -n "${mesh}" ]] && [[ -s "${mesh}" ]]; then
      log_ok "TripoSR smoke OK ($(du -h "${mesh}" | awk '{print $1}') mesh.obj)"
      touch "${marker}" \
        || die "install_triposr_smoke (touch marker failed)"
      rm -rf "${out}"
      return 0
    fi
    log_err "TripoSR smoke ran without error but produced no mesh.obj — see ${out}/smoke.log"
    die "install_triposr_smoke (no mesh.obj after run.py)"
  fi
  log_err "TripoSR smoke FAILED — see ${out}/smoke.log:"
  tail -n 30 "${out}/smoke.log" >&2 || true
  die "install_triposr_smoke (run.py exited non-zero)"
}

install_triposr() {
  log_step "TripoSR (image → 3D)"
  if [[ "${SKIP_3D:-0}" == "1" ]]; then
    log_skip "TripoSR install skipped (--skip-3d)"
    return 0
  fi

  install_triposr_clone
  install_triposr_venv
  install_triposr_pip
  install_triposr_mps_patch
  install_triposr_smoke
}
