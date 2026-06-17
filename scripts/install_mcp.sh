#!/usr/bin/env bash
# install_mcp.sh — set up the Godot MCP server (hi-godot/godot-ai).
#
# What this script does:
#   1. brew install uv (the Python package manager hi-godot requires).
#   2. git clone hi-godot/godot-ai into ${MCP_CACHE_DIR}.
#   3. Copy the Godot AI addon into ${PROJECT_DIR}/addons/godot_ai/ so it ships
#      with the user's project.
#   4. Write .vscode/mcp.json under the "servers" root key (VS Code Copilot
#      agent-mode format).
#
# The MCP server itself is started by the Godot AI plugin when the user opens
# the project in Godot — there is no daemon to run here.

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
  echo "install_mcp.sh is a library; source it from install_macos.sh." >&2
  exit 2
fi

: "${MCP_CACHE_DIR:=${PROJECT_DIR:-.}/tools/.cache/godot-ai}"
: "${PROJECT_DIR:=$(pwd)}"

install_mcp_uv() {
  if have uv; then
    log_skip "uv already installed: $(uv --version 2>/dev/null || echo unknown)"
    return 0
  fi
  log_info "brew install uv (Python package manager required by hi-godot)"
  brew install uv \
    || die "install_mcp_uv (brew install uv failed)"
}

install_mcp_clone() {
  if [[ -d "${MCP_CACHE_DIR}/.git" ]]; then
    log_skip "hi-godot/godot-ai already cloned at ${MCP_CACHE_DIR}"
    git -C "${MCP_CACHE_DIR}" pull --ff-only \
      || log_warn "git pull failed; keeping current checkout"
    return 0
  fi
  mkdir -p "${MCP_CACHE_DIR%/*}" \
    || die "install_mcp_clone (mkdir cache parent failed)"
  log_info "git clone hi-godot/godot-ai → ${MCP_CACHE_DIR}"
  git clone --depth 1 https://github.com/hi-godot/godot-ai.git "${MCP_CACHE_DIR}" \
    || die "install_mcp_clone (git clone failed)"
}

install_mcp_addon() {
  local addon_src="${MCP_CACHE_DIR}/plugin/addons/godot_ai"
  local addon_dst="${PROJECT_DIR}/addons/godot_ai"

  if [[ -d "${addon_dst}" ]] && [[ -f "${addon_dst}/plugin.cfg" ]]; then
    log_skip "Godot AI addon already present at ${addon_dst}"
    return 0
  fi

  mkdir -p "${PROJECT_DIR}/addons" \
    || die "install_mcp_addon (mkdir addons failed)"

  if [[ ! -d "${addon_src}" ]]; then
    log_warn "Addon source missing: ${addon_src} (the upstream repo layout may have changed)"
    log_warn "Open ${MCP_CACHE_DIR} and copy the correct addons/<name> directory manually."
    return 0
  fi

  cp -R "${addon_src}" "${addon_dst}" \
    || die "install_mcp_addon (cp -R failed)"
  log_ok "Godot AI addon installed at ${addon_dst}"
}

install_mcp_config() {
  local mcp_file="${PROJECT_DIR}/.vscode/mcp.json"

  if [[ -f "${mcp_file}" ]] && grep -q '"godot-ai"' "${mcp_file}" 2>/dev/null; then
    log_skip ".vscode/mcp.json already wires godot-ai"
    return 0
  fi

  mkdir -p "$(dirname "${mcp_file}")" \
    || die "install_mcp_config (mkdir .vscode failed)"

  cat > "${mcp_file}" <<'JSON'
{
  "$schema": "https://raw.githubusercontent.com/microsoft/vscode/main/extensions/mcp-server/mcp.schema.json",
  "servers": {
    "godot-ai": {
      "type": "http",
      "url": "http://127.0.0.1:8000/mcp"
    }
  }
}
JSON
  log_ok "Wrote ${mcp_file}"
  log_warn "MCP server is only reachable while the Godot editor is open with the Godot AI plugin enabled."
}

install_mcp() {
  log_step "Godot MCP server (hi-godot/godot-ai) + VS Code wiring"
  install_mcp_uv
  install_mcp_clone
  install_mcp_addon
  install_mcp_config
}
