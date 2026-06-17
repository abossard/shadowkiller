#!/usr/bin/env bash
# install_stable_audio.sh — install Stable Audio 3 Small MLX tooling.

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
  echo "install_stable_audio.sh is a library; source it from install_macos.sh." >&2
  exit 2
fi

: "${STABLE_AUDIO_DIR:=${PROJECT_DIR:-.}/tools/stable-audio-3}"

STABLE_AUDIO_REPO_URL="https://github.com/Stability-AI/stable-audio-3.git"
STABILITY_AI_COMMUNITY_LICENSE_URL="https://stability.ai/community-license-agreement"

# Canonical outer paths sa3 actually loads from (resolved relative to
# ${STABLE_AUDIO_DIR}/optimized/mlx/scripts/.. = ${STABLE_AUDIO_DIR}/optimized/mlx).
# Doctor and bootstrap-presence checks read only this directory — no fallback
# walk of ${HOME}/.cache (which can hang for minutes on missing override dirs).
stable_audio_weight_path() {
  local name="$1"
  [[ -d "${STABLE_AUDIO_DIR}" ]] || return 1
  local p="${STABLE_AUDIO_DIR}/optimized/mlx/models/mlx/${name}"
  [[ -e "${p}" ]] && printf '%s\n' "${p}"
}

stable_audio_required_weights_present() {
  local name
  for name in dit_sm-music_f16.npz dit_sm-sfx_f16.npz same_s_decoder_f32.npz t5gemma_f16.npz; do
    [[ -n "$(stable_audio_weight_path "${name}")" ]] || return 1
  done
}

install_stable_audio_clone() {
  if [[ -d "${STABLE_AUDIO_DIR}/.git" ]]; then
    log_skip "stable-audio-3 already cloned at ${STABLE_AUDIO_DIR}"
    return 0
  fi

  mkdir -p "$(dirname "${STABLE_AUDIO_DIR}")" \
    || die "install_stable_audio_clone (mkdir parent failed)"
  log_info "git clone stable-audio-3 → ${STABLE_AUDIO_DIR}"
  git clone --depth 1 "${STABLE_AUDIO_REPO_URL}" "${STABLE_AUDIO_DIR}" \
    || die "install_stable_audio_clone (git clone failed)"
}

install_stable_audio_bootstrap() {
  local mlx_dir="${STABLE_AUDIO_DIR}/optimized/mlx"
  local sa3="${mlx_dir}/sa3"
  local marker="${STABLE_AUDIO_DIR}/.shadowkiller_bootstrap_done"
  local nested="${mlx_dir}/stable-audio-3"
  local bootstrap_status=0

  # Upstream optimized/mlx/bootstrap.sh re-clones the entire repo into a
  # nested subdirectory. Weights are symlinks into the HF cache, but the
  # nested repo source + its own .venv waste ~296 MB. The sa3 CLI resolves
  # paths relative to ${STABLE_AUDIO_DIR}/optimized/mlx/ (the outer), so the
  # nested copy is unused. Remove it whenever we see it — applies on first
  # install AND on later re-runs that pre-date this cleanup step.
  if [[ -d "${nested}" ]]; then
    log_info "remove unused nested re-clone at ${nested}"
    rm -rf "${nested}" \
      || log_warn "could not remove ${nested}; safe to ignore but wastes ~296 MB"
  fi

  if [[ -f "${marker}" ]] && [[ -e "${sa3}" ]] && stable_audio_required_weights_present; then
    log_skip "Stable Audio 3 bootstrap already completed"
    return 0
  fi

  if [[ -e "${sa3}" ]] && stable_audio_required_weights_present; then
    log_skip "Stable Audio 3 MLX CLI and small weights already present"
    touch "${marker}" \
      || die "install_stable_audio_bootstrap (touch marker failed)"
    return 0
  fi

  if [[ ! -f "${mlx_dir}/bootstrap.sh" ]]; then
    die "install_stable_audio_bootstrap (${mlx_dir}/bootstrap.sh missing)"
  fi

  log_info "bash optimized/mlx/bootstrap.sh"
  (cd "${mlx_dir}" && bash bootstrap.sh) \
    || bootstrap_status=$?

  if (( bootstrap_status != 0 )); then
    if [[ -e "${sa3}" ]]; then
      log_warn "bootstrap.sh exited non-zero after headless setup; license/info: ${STABILITY_AI_COMMUNITY_LICENSE_URL}"
      log_warn "Continuing with upstream weight pre-download because the sa3 CLI is present."
    else
      log_warn "Stable Audio bootstrap failed. Check/accept the license: ${STABILITY_AI_COMMUNITY_LICENSE_URL}"
      die "install_stable_audio_bootstrap (bootstrap.sh failed; see ${STABILITY_AI_COMMUNITY_LICENSE_URL})"
    fi
  fi

  log_info "pre-download Stable Audio 3 Small MLX weights"
  (cd "${mlx_dir}" && ./install.sh -y --download sm-music,sm-sfx) \
    || die "install_stable_audio_bootstrap (install.sh --download sm-music,sm-sfx failed)"

  [[ -e "${sa3}" ]] && stable_audio_required_weights_present \
    || die "install_stable_audio_bootstrap (expected sa3 CLI + small MLX weights after bootstrap)"

  # Bootstrap may have re-created the nested clone; sweep again before marking done.
  if [[ -d "${nested}" ]]; then
    log_info "remove unused nested re-clone at ${nested} (post-bootstrap sweep)"
    rm -rf "${nested}" \
      || log_warn "could not remove ${nested}; safe to ignore but wastes ~296 MB"
  fi

  touch "${marker}" \
    || die "install_stable_audio_bootstrap (touch marker failed)"
}

install_stable_audio() {
  log_step "Stable Audio 3 Small (audio)"
  if [[ "${SKIP_AUDIO:-0}" == "1" ]]; then
    log_skip "Stable Audio 3 install skipped (--skip-audio)"
    return 0
  fi

  log_warn "Stable Audio 3 uses the Stability AI Community License: ${STABILITY_AI_COMMUNITY_LICENSE_URL}"
  install_stable_audio_clone
  install_stable_audio_bootstrap
}
