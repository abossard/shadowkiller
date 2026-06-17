#!/usr/bin/env bash
# install_sf3d.sh — install SF3D / Stable Fast 3D on macOS.

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
  echo "install_sf3d.sh is a library; source it from install_macos.sh." >&2
  exit 2
fi

: "${SF3D_DIR:=${PROJECT_DIR:-.}/tools/stable-fast-3d}"
: "${COMFYUI_PYTHON:=python3.12}"

SF3D_REPO_URL="https://github.com/Stability-AI/stable-fast-3d.git"
SF3D_HF_MODEL_ID="stabilityai/stable-fast-3d"
SF3D_HF_MODEL_URL="https://huggingface.co/stabilityai/stable-fast-3d"

install_sf3d_clone() {
  if [[ -d "${SF3D_DIR}/.git" ]]; then
    log_skip "SF3D already cloned at ${SF3D_DIR}"
    return 0
  fi

  mkdir -p "$(dirname "${SF3D_DIR}")" \
    || die "install_sf3d_clone (mkdir parent failed)"
  log_info "git clone SF3D → ${SF3D_DIR}"
  git clone --depth 1 "${SF3D_REPO_URL}" "${SF3D_DIR}" \
    || die "install_sf3d_clone (git clone failed)"
}

install_sf3d_libomp() {
  # WHY: SF3D's macOS texture baker needs clang OpenMP support for -fopenmp.
  if have_formula libomp; then
    log_skip "libomp already installed"
    return 0
  fi

  log_info "brew install libomp (required for SF3D OpenMP support on macOS)"
  brew install libomp \
    || die "install_sf3d_libomp (brew install libomp failed)"
}

install_sf3d_venv() {
  local venv="${SF3D_DIR}/venv"
  if [[ -d "${venv}" ]] && [[ -x "${venv}/bin/python" ]]; then
    log_skip "SF3D Python venv already exists at ${venv}"
    return 0
  fi

  if ! have "${COMFYUI_PYTHON}"; then
    log_warn "${COMFYUI_PYTHON} not on PATH yet. Try: brew link python@3.12 --force"
    log_warn "Or restart your shell so brew's keg-only python is reachable."
    die "install_sf3d_venv (${COMFYUI_PYTHON} not found)"
  fi

  log_info "create SF3D venv at ${venv} using ${COMFYUI_PYTHON}"
  "${COMFYUI_PYTHON}" -m venv "${venv}" \
    || die "install_sf3d_venv (venv creation failed)"
}

install_sf3d_source_shims() {
  # WHY: running run.py from the repo root sees the outer helper folders first.
  # Tiny package shims make `import uv_unwrapper` / `import texture_baker` resolve
  # to the compiled inner packages instead of to empty namespace packages.
  if [[ -f "${SF3D_DIR}/uv_unwrapper/__init__.py" ]]; then
    log_skip "SF3D uv_unwrapper source shim already present"
  else
    log_info "write SF3D uv_unwrapper source shim"
    printf 'from .uv_unwrapper import *\n' > "${SF3D_DIR}/uv_unwrapper/__init__.py" \
      || die "install_sf3d_source_shims (write uv_unwrapper shim failed)"
  fi

  if [[ -f "${SF3D_DIR}/texture_baker/__init__.py" ]]; then
    log_skip "SF3D texture_baker source shim already present"
  else
    log_info "write SF3D texture_baker source shim"
    printf 'from .texture_baker import *\n' > "${SF3D_DIR}/texture_baker/__init__.py" \
      || die "install_sf3d_source_shims (write texture_baker shim failed)"
  fi
}

install_sf3d_pip() {
  local venv="${SF3D_DIR}/venv"
  local pip="${venv}/bin/pip"
  local python="${venv}/bin/python"
  local marker="${SF3D_DIR}/.shadowkiller_pip_done"
  local demo_reqs="${SF3D_DIR}/requirements-demo.txt"
  local core_reqs="${SF3D_DIR}/.shadowkiller-requirements-core.txt"
  local libomp_prefix

  if [[ ! -x "${pip}" ]]; then
    die "install_sf3d_pip (venv missing — run install_sf3d_venv first)"
  fi

  # WHY: sf3d, texture_baker, uv_unwrapper are namespace packages only importable
  # from the repo root. Run the check from ${SF3D_DIR} so idempotency works
  # regardless of the caller's working directory.
  if [[ -f "${marker}" ]] && \
     (cd "${SF3D_DIR}" && "${python}" -c 'import torch, rembg, trimesh, sf3d, gpytoolbox' >/dev/null 2>&1) && \
     (cd "${SF3D_DIR}" && "${python}" -c 'import texture_baker, uv_unwrapper' >/dev/null 2>&1) && \
     ([[ ! -f "${demo_reqs}" ]] || "${python}" -c 'import gradio' >/dev/null 2>&1); then
    log_skip "SF3D Python dependencies already installed in venv"
    return 0
  fi

  libomp_prefix="$(brew --prefix libomp 2>/dev/null || true)"

  log_info "upgrade pip, setuptools 69.5.1, and wheel inside SF3D venv"
  "${pip}" install --upgrade pip 'setuptools==69.5.1' wheel \
    || die "install_sf3d_pip (pip/setuptools/wheel upgrade failed)"

  # WHY: upstream requires a platform-matching PyTorch before the repo deps work.
  log_info "pip install PyTorch stable (MPS built-in)"
  "${pip}" install torch torchvision torchaudio \
    || die "install_sf3d_pip (torch stable install failed)"

  if [[ ! -f "${SF3D_DIR}/requirements.txt" ]]; then
    die "install_sf3d_pip (requirements.txt missing after clone)"
  fi

  log_info "pip install SF3D core requirements from requirements.txt"
  (
    cd "${SF3D_DIR}" || exit 1
    grep -Ev '^(gpytoolbox==.*|\./texture_baker/|\./uv_unwrapper/)$' requirements.txt > "${core_reqs}" \
      || exit 1
    if [[ -n "${libomp_prefix}" ]]; then
      CPPFLAGS="-I${libomp_prefix}/include" \
      LDFLAGS="-L${libomp_prefix}/lib -Wl,-rpath,${libomp_prefix}/lib" \
      CFLAGS="-Xpreprocessor -fopenmp -I${libomp_prefix}/include" \
      CXXFLAGS="-Xpreprocessor -fopenmp -I${libomp_prefix}/include" \
      CMAKE_POLICY_VERSION_MINIMUM=3.5 \
      "${pip}" install -r "${core_reqs}"
    else
      CMAKE_POLICY_VERSION_MINIMUM=3.5 "${pip}" install -r "${core_reqs}"
    fi
  ) || die "install_sf3d_pip (core requirements install failed)"

  log_info "pip install gpytoolbox==0.2.0 (upstream pin — optional, only for --remesh_option)"
  if ! "${pip}" install --no-build-isolation gpytoolbox==0.2.0 2>/dev/null; then
    if ! "${pip}" install gpytoolbox 2>/dev/null; then
      log_warn "gpytoolbox failed to build (known upstream issue #54 on macOS)."
      log_warn "SF3D will work without it — --remesh_option triangle/quad will be unavailable."
      log_warn "Patching sf3d/models/mesh.py to make the import lazy..."
      local mesh_py="${SF3D_DIR}/sf3d/models/mesh.py"
      if [[ -f "${mesh_py}" ]] && grep -q '^import gpytoolbox$' "${mesh_py}"; then
        perl -i -pe 's/^import gpytoolbox$/try:\n    import gpytoolbox\nexcept ImportError:\n    gpytoolbox = None  # only needed for --remesh_option != none/' "${mesh_py}" \
          || log_warn "Could not patch mesh.py; remeshing will crash if used"
      fi
    fi
  fi

  log_info "pip install local SF3D native extensions in editable mode"
  (
    cd "${SF3D_DIR}" || exit 1
    if [[ -n "${libomp_prefix}" ]]; then
      CPPFLAGS="-I${libomp_prefix}/include" \
      LDFLAGS="-L${libomp_prefix}/lib -Wl,-rpath,${libomp_prefix}/lib" \
      CFLAGS="-Xpreprocessor -fopenmp -I${libomp_prefix}/include" \
      CXXFLAGS="-Xpreprocessor -fopenmp -I${libomp_prefix}/include" \
      "${pip}" install --no-build-isolation -e ./texture_baker -e ./uv_unwrapper
    else
      "${pip}" install --no-build-isolation -e ./texture_baker -e ./uv_unwrapper
    fi
  ) || die "install_sf3d_pip (native extension install failed)"

  install_sf3d_source_shims

  if [[ -f "${demo_reqs}" ]]; then
    log_info "pip install -r stable-fast-3d/requirements-demo.txt"
    (
      cd "${SF3D_DIR}" || exit 1
      "${pip}" install -r requirements-demo.txt
    ) || die "install_sf3d_pip (requirements-demo.txt install failed)"
  else
    log_skip "requirements-demo.txt not present upstream"
  fi

  rm -f "${core_reqs}" \
    || die "install_sf3d_pip (cleanup requirements scratch file failed)"
  touch "${marker}" \
    || die "install_sf3d_pip (touch marker failed)"
}

install_sf3d_import_shims() {
  local uv_init="${SF3D_DIR}/uv_unwrapper/__init__.py"
  local tb_init="${SF3D_DIR}/texture_baker/__init__.py"

  if [[ -f "${uv_init}" ]] && grep -q 'from \.uv_unwrapper import Unwrapper' "${uv_init}"; then
    log_skip "SF3D uv_unwrapper import shim already present"
  else
    log_info "write SF3D uv_unwrapper import shim for run.py"
    cat >"${uv_init}" <<'EOF'
from .uv_unwrapper import Unwrapper

__all__ = ["Unwrapper"]
EOF
  fi

  if [[ -f "${tb_init}" ]] && grep -q 'from \.texture_baker import TextureBaker' "${tb_init}"; then
    log_skip "SF3D texture_baker import shim already present"
  else
    log_info "write SF3D texture_baker import shim for run.py"
    cat >"${tb_init}" <<'EOF'
from .texture_baker import TextureBaker

__all__ = ["TextureBaker"]
EOF
  fi
}

install_sf3d_smoke() {
  local venv="${SF3D_DIR}/venv"
  local python="${venv}/bin/python"
  local marker="${SF3D_DIR}/.shadowkiller_smoke_passed"
  local skipped_marker="${SF3D_DIR}/.shadowkiller_smoke_skipped_hf_auth"
  local examples_dir="${SF3D_DIR}/demo_files/examples"
  local sample="${examples_dir}/chair1.png"
  local out="${SF3D_DIR}/.shadowkiller-sf3d-smoke-${RANDOM}$$"
  local log="${SF3D_DIR}/.shadowkiller-sf3d-smoke.log"
  local mesh=""
  local -a smoke_args=()
  local candidate

  if [[ -f "${marker}" ]]; then
    log_skip "SF3D end-to-end smoke already passed"
    return 0
  fi
  if [[ ! -x "${python}" ]]; then
    die "install_sf3d_smoke (venv missing — run install_sf3d_venv first)"
  fi
  if [[ ! -d "${examples_dir}" ]]; then
    log_warn "No demo_files/examples directory found in ${SF3D_DIR} — skipping smoke test."
    return 0
  fi
  if [[ ! -f "${sample}" ]]; then
    for candidate in "${examples_dir}"/*.png "${examples_dir}"/*.jpg "${examples_dir}"/*.jpeg; do
      if [[ -f "${candidate}" ]]; then
        sample="${candidate}"
        break
      fi
    done
  fi
  if [[ ! -f "${sample}" ]]; then
    log_warn "No SF3D sample image found in ${examples_dir} — skipping smoke test."
    return 0
  fi

  if ! confirm "Run the SF3D smoke test and download the gated Hugging Face model if needed (~multi-GB)?"; then
    log_warn "Skipped SF3D smoke. Re-run install.sh without --skip-3d after accepting the prompt."
    return 0
  fi

  rm -f "${skipped_marker}" \
    || die "install_sf3d_smoke (clear skipped marker failed)"
  rm -rf "${out}" \
    || die "install_sf3d_smoke (clear output dir failed)"
  mkdir -p "${out}" \
    || die "install_sf3d_smoke (mkdir output dir failed)"

  # WHY: MPS path crashes in texture_baker (missing baker.h — upstream issue #54).
  # CPU mode works fully and produces the PBR .glb (~60s on 64 GB M-series).
  # When upstream fixes the Metal texture baker, switch back to --device mps.
  smoke_args=( "${sample}" --output-dir "${out}" --device cpu )

  log_info "SF3D smoke sample: $(basename "${sample}")"
  log_info "SF3D end-to-end smoke (device=cpu, output=${out})"
  if OMP_NUM_THREADS=1 KMP_DUPLICATE_LIB_OK=TRUE PYTORCH_ENABLE_MPS_FALLBACK=1 "${python}" "${SF3D_DIR}/run.py" \
        "${smoke_args[@]}" \
        >"${log}" 2>&1; then
    for candidate in "${out}/0/mesh.glb" "${out}/mesh.glb"; do
      if [[ -s "${candidate}" ]]; then
        mesh="${candidate}"
        break
      fi
    done
    if [[ -n "${mesh}" ]]; then
      log_ok "SF3D smoke OK ($(du -h "${mesh}" | awk '{print $1}') mesh.glb)"
      touch "${marker}" \
        || die "install_sf3d_smoke (touch marker failed)"
      rm -rf "${out}" \
        || die "install_sf3d_smoke (cleanup output dir failed)"
      return 0
    fi
    log_err "SF3D smoke ran without error but produced no mesh.glb — see ${log}"
    die "install_sf3d_smoke (no mesh.glb after run.py)"
  fi

  if grep -Eiq 'GatedRepoError|Access to model .* is restricted|401 Client Error|huggingface-cli login|request access' "${log}"; then
    log_warn "SF3D smoke skipped: Hugging Face access is required for ${SF3D_HF_MODEL_ID}."
    log_warn "Accept the model license at ${SF3D_HF_MODEL_URL} and run huggingface-cli login inside ${venv}."
    touch "${skipped_marker}" \
      || die "install_sf3d_smoke (touch skipped marker failed)"
    rm -rf "${out}" \
      || die "install_sf3d_smoke (cleanup gated output dir failed)"
    return 0
  fi

  log_err "SF3D smoke FAILED — see ${log}:"
  tail -n 30 "${log}" >&2 || true
  die "install_sf3d_smoke (run.py exited non-zero)"
}

install_sf3d() {
  log_step "SF3D / Stable Fast 3D (image → 3D)"
  if [[ "${SKIP_3D:-0}" == "1" ]]; then
    log_skip "SF3D install skipped (--skip-3d)"
    return 0
  fi

  install_sf3d_clone
  install_sf3d_libomp
  install_sf3d_venv
  install_sf3d_pip
  install_sf3d_import_shims
  install_sf3d_smoke
}
