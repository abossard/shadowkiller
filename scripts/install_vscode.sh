#!/usr/bin/env bash
# install_vscode.sh — install VS Code and the pinned extensions.
# Research-verified extension IDs (live Marketplace 2026-06-15):
#   geequlim.godot-tools          ← user wrote godotengine.godot-tools but THAT 404s
#   ms-dotnettools.csdevkit
#
# GitHub Copilot + Copilot Chat are BUNDLED in VS Code 1.124+ stable as built-in
# extensions (located at <app>/Contents/Resources/app/extensions/copilot and
# .../github-copilot-chat). Trying `code --install-extension GitHub.copilot`
# fails because the marketplace version's pack member github.copilot-chat
# cannot be downgraded over the newer built-in. Users sign in to Copilot
# through the VS Code GUI instead — there is no marketplace install step.

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
  echo "install_vscode.sh is a library; source it from install_macos.sh." >&2
  exit 2
fi

VSCODE_EXTENSIONS=(
  "geequlim.godot-tools"
  "ms-dotnettools.csdevkit"
)

# Extensions VS Code 1.124+ ships built-in (do not try to install; just verify).
# Note: VS Code 1.124 ships Copilot + Chat as a SINGLE unified bundled extension
# (one `copilot` directory under <app>/Contents/Resources/app/extensions/).
# The chat functionality is part of the same bundle — checking GitHub.copilot is sufficient.
VSCODE_BUILTIN_EXTENSIONS=(
  "GitHub.copilot"
)

install_vscode() {
  log_step "Visual Studio Code + extensions"

  if have_cask visual-studio-code; then
    log_skip "visual-studio-code cask already installed"
  elif have code; then
    log_skip "'code' CLI present; assuming VS Code is installed via another channel"
  else
    if ! confirm "Install Visual Studio Code (~250 MB) via brew cask?"; then
      log_warn "Skipped VS Code. Extensions cannot be installed without the 'code' CLI."
      return 0
    fi
    brew install --cask visual-studio-code \
      || die "install_vscode (brew install --cask visual-studio-code failed)"
  fi

  if ! have code; then
    log_warn "'code' CLI not on PATH. Open VS Code → Cmd+Shift+P → 'Shell Command: Install code command in PATH'."
    log_warn "Then re-run this installer to add the extensions."
    return 0
  fi

  for ext in "${VSCODE_EXTENSIONS[@]}"; do
    if have_extension "$ext"; then
      log_skip "VS Code extension already installed: $ext"
      continue
    fi
    log_info "Installing VS Code extension: $ext"
    code --install-extension "$ext" \
      || die "install_vscode (code --install-extension $ext failed)"
  done

  # Bundled extensions are verified, not installed.
  for ext in "${VSCODE_BUILTIN_EXTENSIONS[@]}"; do
    if have_extension "$ext"; then
      log_skip "VS Code bundled extension present: $ext"
    else
      log_warn "Bundled extension missing: $ext — your VS Code build may pre-date 1.124."
      log_warn "Install manually if needed: code --install-extension $ext"
    fi
  done
}
