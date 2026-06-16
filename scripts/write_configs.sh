#!/usr/bin/env bash
# write_configs.sh — create the static project config files:
#   .github/copilot-instructions.md
#   project.godot
# .vscode/mcp.json is written by install_mcp.sh.

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
  echo "write_configs.sh is a library; source it from install_macos.sh." >&2
  exit 2
fi

: "${PROJECT_DIR:=$(pwd)}"

write_copilot_instructions() {
  local out="${PROJECT_DIR}/.github/copilot-instructions.md"
  if [[ -f "${out}" ]]; then
    log_skip ".github/copilot-instructions.md already exists (not overwriting)"
    return 0
  fi
  mkdir -p "$(dirname "${out}")" \
    || die "write_copilot_instructions (mkdir failed)"

  cat > "${out}" <<'MD'
# Copilot instructions for this Godot 4 .NET project

These instructions tune GitHub Copilot (inline + chat + agent mode) for a Godot
4.6 project that uses both GDScript and C# (.NET). Keep them small and concrete
— Copilot weights them heavily.

## Engine + language

- Target **Godot 4.6** APIs. Do not suggest Godot 3.x patterns (e.g. `KinematicBody`,
  `yield`, `tool` keyword). Use Godot 4 equivalents (`CharacterBody2D/3D`, `await`,
  `@tool`).
- Prefer **GDScript** for editor tooling, scene scripts, and tight gameplay loops.
  Prefer **C#** for systems with heavy logic, async work, NuGet integration, or
  cross-platform libraries the team already uses.
- In GDScript: use **static typing** for every variable and signature
  (`var hp: int = 0`, `func take_damage(amount: int) -> void:`). Untyped code is
  the exception, not the default.
- In C#: target **.NET 8 LTS** (required by Godot 4.6). Use file-scoped namespaces
  and `partial class` for engine-bound types.

## Project conventions

- **One scene = one root script.** Compose with child nodes that have small,
  focused scripts. Keep the root script under ~150 lines; split when it grows.
- **Signals over polling.** Connect signals via code in `_ready()` with
  `connect(...)` and explicit `Callable` (GDScript) or `+= OnEvent` (C#).
- **No `get_node("$/Long/Brittle/Path")`.** Use `@onready var foo: Node = $Foo`
  (GDScript) or `[Export] public NodePath FooPath; public Node Foo;` (C#).
- **Resources for data.** Tunables (enemy stats, weapon configs) live in
  `Resource` subclasses under `res://data/`, not in code constants.
- Use **`@export`** for any value a designer should be able to tweak from the
  inspector.
- File layout:
  ```
  res://
    scenes/        // .tscn files grouped by feature
    scripts/       // GDScript .gd files (mirroring scenes/)
    csharp/        // C# files, namespace = Project.<Feature>
    data/          // Resource .tres files
    addons/        // Plugins (e.g. godot_ai)
  ```

## Testing

- Add **GUT** (Godot Unit Test) tests under `res://tests/` for GDScript.
- For C#, use **xUnit** in a separate `.csproj` referenced from the project's
  solution. Do not test private methods; test public behavior via the API the
  rest of the game uses.

## What NOT to do

- Do **not** write code that talks to private engine internals via reflection.
- Do **not** invent extension methods on built-in types (`Vector2`, `Node`)
  without an explicit request — they make handoff to non-Copilot devs painful.
- Do **not** silently swallow errors. Use `push_error()` / `GD.PushError()` so
  Godot's editor surfaces them.

## When using the Godot AI MCP server (agent mode)

- Prefer `scene_manage` and `node_manage` tools to edit scenes — they are
  transactional and leave the editor in a consistent state.
- For multi-step refactors, group calls with `batch_execute` so a failure
  rolls everything back.
- Use `logs_read source=editor` to surface parse errors after a script edit,
  and `logs_read source=game` after a run to see runtime errors.
MD
  log_ok "Wrote ${out}"
}

write_project_godot() {
  local out="${PROJECT_DIR}/project.godot"
  if [[ -f "${out}" ]]; then
    log_skip "project.godot already exists (not overwriting)"
    return 0
  fi

  # Minimal project.godot:
  #   - config_version=5 for Godot 4.x
  #   - Names the project
  #   - Enables the GDScript language server on TCP 6005 (matches the godot-tools default)
  # Note: external-editor settings (open .gd in VS Code) live in user-level
  # Editor Settings, NOT project.godot. See README.
  cat > "${out}" <<'INI'
; Engine configuration file.
; It's best edited using the editor UI and not directly,
; since the parameters that go here are not all obvious.
;
; Format:
;   [section] ; section goes between []
;   param=value ; assign values to parameters

config_version=5

[application]

config/name="Shadowkiller"
config/description="Open-source vibe-coding game-dev stack starter project."
config/features=PackedStringArray("4.6", "C#", "Forward Plus")

[dotnet]

project/assembly_name="Shadowkiller"

[network]

; Default port the geequlim.godot-tools VS Code extension connects to.
language_server/remote_host="127.0.0.1"
language_server/remote_port=6005
language_server/enable_smart_resolve=true
language_server/show_native_symbols_in_editor=false
INI
  log_ok "Wrote ${out}"
  log_warn "First time using C#: open the project in Godot once and create a C# script — Godot generates the .csproj/.sln on demand."
  log_warn "To open .gd files in VS Code on double-click: Godot → Editor → Editor Settings → Text Editor → External → check 'Use External Editor', exec_path=$(command -v code || echo '/opt/homebrew/bin/code'), exec_flags={project} --goto {file}:{line}:{col}"
}

write_configs() {
  log_step "Project config files"
  write_copilot_instructions
  write_project_godot
}
