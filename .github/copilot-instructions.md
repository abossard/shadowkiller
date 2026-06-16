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
