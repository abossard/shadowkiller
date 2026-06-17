# Shadowkiller — open-source vibe-coding game-dev stack

A research-verified macOS installer for a fully open-source game-dev stack: **Godot 4 .NET + VS Code + GitHub Copilot agent mode + a Godot MCP server + ComfyUI/SDXL**.

> Status: macOS (Apple Silicon primary, Intel best-effort) is the only fully-implemented target. Windows is stubbed — see [Windows support: coming soon](#windows-support-coming-soon).

---

## TL;DR

```bash
bash install.sh                  # install everything (will prompt before each multi-GB download)
bash install.sh --skip-models    # skip the SDXL checkpoint (~7 GB)
bash install.sh --skip-3d --skip-audio    # skip SF3D (image → 3D) + Stable Audio installs
bash install.sh --yes            # auto-confirm every prompt (use with care)
bash scripts/doctor.sh           # post-install verification
```

---

## What gets installed

| Component | Source | Where |
|---|---|---|
| Homebrew | `https://brew.sh` (official) | `/opt/homebrew` (Apple Silicon) or `/usr/local` (Intel) |
| Godot 4.6.3 (.NET) | `brew install --cask godot-mono` | `/Applications/Godot_mono.app`, shim `godot-mono` on PATH |
| .NET 8 SDK | Auto-pulled by `godot-mono` cask (`dotnet-sdk` cask) | brew prefix |
| VS Code | `brew install --cask visual-studio-code` | `/Applications/Visual Studio Code.app` |
| VS Code extensions | `code --install-extension <id>` | user profile |
| `uv` (Python pkg mgr) | `brew install uv` | brew prefix |
| Python 3.12 | `brew install python@3.12` | brew prefix |
| hi-godot/godot-ai MCP server | git clone (cached) | `${HOME}/.cache/shadowkiller/godot-ai` |
| Godot AI plugin (the addon) | copied from the cache | `${PROJECT_DIR}/addons/godot_ai/` |
| ComfyUI | `git clone github.com/Comfy-Org/ComfyUI` | `${HOME}/ComfyUI` (override via `COMFYUI_DIR`) |
| ComfyUI venv + PyTorch (stable) | `python3.12 -m venv` then `pip install torch …` | `${COMFYUI_DIR}/venv` |
| ComfyUI Manager | `git clone github.com/Comfy-Org/ComfyUI-Manager` | `${COMFYUI_DIR}/custom_nodes/comfyui-manager` |
| SDXL base checkpoint | HuggingFace `stabilityai/stable-diffusion-xl-base-1.0` | `${COMFYUI_DIR}/models/checkpoints/sd_xl_base_1.0.safetensors` |
| SF3D / Stable Fast 3D | `git clone github.com/Stability-AI/stable-fast-3d` | `${HOME}/stable-fast-3d` (override via `SF3D_DIR`) |
| Stable Audio 3 Small | `git clone github.com/Stability-AI/stable-audio-3` + upstream MLX bootstrap | `${HOME}/stable-audio-3` (override via `STABLE_AUDIO_DIR`) |

Project config files written into the **current directory** (override with `PROJECT_DIR=...`):

| File | Purpose |
|---|---|
| `.vscode/mcp.json` | Wires the Godot MCP server under the **`servers`** root key (the VS Code Copilot agent-mode format, GA since v1.99). |
| `.github/copilot-instructions.md` | Godot 4 / GDScript / C# conventions Copilot reads on every chat/agent turn. |
| `project.godot` | Minimal Godot 4.6 project with C# enabled, GDScript language server on TCP 6005, VS Code wired as the external editor. |

### Environment overrides

| Variable | Default | Purpose |
|---|---|---|
| `COMFYUI_DIR` | `${HOME}/ComfyUI` | ComfyUI clone + venv root |
| `MODELS_DIR` | `${COMFYUI_DIR}/models` | ComfyUI model directory |
| `SF3D_DIR` | `${HOME}/stable-fast-3d` | SF3D clone + venv root |
| `STABLE_AUDIO_DIR` | `${HOME}/stable-audio-3` | Stable Audio 3 clone root |
| `MCP_CACHE_DIR` | `${HOME}/.cache/shadowkiller/godot-ai` | hi-godot/godot-ai clone cache |
| `PROJECT_DIR` | current directory | Where project config files are written |
| `COMFYUI_PYTHON` | `python3.12` | Python used for ComfyUI and SF3D venvs |

---

## Prerequisites

- macOS 14 (Sonoma) or newer recommended (required for PyTorch MPS).
  Older macOS works for everything except ML — the installer warns but proceeds.
- ~20 GB free disk (Godot + .NET SDK + VS Code + ComfyUI + PyTorch + SDXL + SF3D + Stable Audio weights).
- Xcode Command Line Tools (the installer prompts if missing).
- A GitHub Copilot subscription (the extensions install fine without it; you just can't *use* Copilot until you sign in).

---

## Quick start

```bash
# 1. Clone or `cd` into a fresh, empty folder for your game project.
cd ~/games/my-vibe-game

# 2. Copy install.sh + scripts/ from this repo into that folder.
#    (Or just clone this repo and start working inside it.)

# 3. Run the installer. It prompts before each multi-GB download.
bash install.sh

#    Skip the 7 GB SDXL checkpoint if you only want the editor stack:
#    bash install.sh --skip-models

#    Auto-confirm every prompt (run unattended):
#    bash install.sh --yes

# 4. Verify everything landed.
bash scripts/doctor.sh
```

After the installer finishes, you still need to:

1. **Sign in to GitHub Copilot in VS Code** — Command Palette → *GitHub Copilot: Sign In*.
   (VS Code 1.124+ ships Copilot + Chat as a built-in extension — no marketplace install needed.)
2. **Open `project.godot` in Godot once** — this generates `.csproj`/`.sln` for the C# side and gives the Godot AI plugin a project to attach to.
3. **Enable the Godot AI plugin** — in Godot: Project → Project Settings → Plugins → check "Godot AI".
4. **Register for the Stability AI Community License** if you use Stable Audio 3 Small commercially: https://stability.ai/community-license-agreement
5. **macOS permission prompts** — the first time the Godot AI plugin runs, macOS may ask for Accessibility / Screen Recording permission. Grant only what you're comfortable with.

---

## How to verify Copilot agent mode sees the Godot MCP tools

1. Open VS Code in the project root (`code .`).
2. Open the project in Godot (the Godot AI plugin starts an HTTP server on `127.0.0.1:8000/mcp`).
3. In VS Code: Cmd+Shift+P → **MCP: List Servers**. You should see `godot-ai` with a green dot.
4. Open Copilot Chat in **Agent** mode (top of the chat panel). Click the *Tools* icon and confirm `godot-ai` tools appear (scene_manage, node_manage, script_manage, batch_execute, …).
5. Try: *"List the nodes in the current scene"* — the agent should call `scene_manage` / `node_manage` and return real data.

If the server shows red: the Godot editor isn't open, or the plugin isn't enabled. The MCP server **only runs while Godot is open**.

---

## How to launch ComfyUI

```bash
cd ${COMFYUI_DIR:-$HOME/ComfyUI}
source venv/bin/activate
python main.py            # opens on http://127.0.0.1:8188
```

The Manager UI appears as a button in the ComfyUI sidebar (it's a regular custom node — no `--enable-manager` flag needed when installed via `git clone` into `custom_nodes/`).

---

## MCP server comparison — why hi-godot, not Coding-Solo

The blueprint defaulted to `Coding-Solo/godot-mcp`. Research disagreed. Live GitHub data fetched on **2026-06-15**:

| Server | ⭐ Stars | Last commit | Tools | CI / tests | VS Code Copilot docs | Notes |
|---|---:|---|---:|---|---|---|
| **hi-godot/godot-ai** ← chosen | 572 | **2026-06-14** | ~41 (120+ ops) | ✅ GH Actions + Codecov + pytest + vitest | ✅ explicit + auto-config | HTTP transport; requires `uv` and a Godot plugin |
| Coding-Solo/godot-mcp | 4,184 | 2026-04-16 | ~15 | ❌ none | ❌ generic JSON only | `npx`-runnable; no plugin needed; **thin tool surface** |
| tomyud1/godot-mcp | 362 | 2026-04-21 | 42 | ✅ vitest | ❌ | npx-runnable; second-best maintained |
| mkdevkit/godot-mcp | 0 | 2026-06-09 | ? | ❌ | ⚠️ has `.vscode/` | 17-day-old repo, no community signal |
| tugcantopaloglu/godot-mcp | 272 | 2026-03-07 | 149 | ✅ vitest | ❌ | **Open security vuln (issue #9, unpatched)** + 100 days stale |
| GodotIQ (salvo10f/godotiq) | 49 | 2026-06-13 | 38 community | ✅ | ❌ | **Freemium** — best tools are Pro-paywalled |
| ee0pdt/Godot-MCP | 579 | 2025-03-19 | ~10 | ❌ | ❌ | **Dead** (15 months) |

**Why hi-godot wins**: shipped yesterday, real CI, real tests, the only one with explicit VS Code Copilot agent-mode docs and an auto-configure button, and the richest tool surface for Godot 4 (scene/node/script/animation/material/audio/debug + a transactional `batch_execute` with rollback).

**When to switch to Coding-Solo**: you want zero plugin installation and `npx`-only. Replace `.vscode/mcp.json` with:

```json
{
  "servers": {
    "godot": {
      "command": "npx",
      "args": ["@coding-solo/godot-mcp"],
      "env": { "GODOT_PATH": "/opt/homebrew/Caskroom/godot-mono/4.6.3/Godot_mono.app/Contents/MacOS/Godot" }
    }
  }
}
```

Then delete `addons/godot_ai/` from the project. You lose the rich tool surface (scene editing, animations, batch transactions) and gain a one-line install.

---

## 2D asset tool comparison

The blueprint defaulted to **SDXL** (Stable Diffusion XL). Alternatives:

| Model | License | Commercial | Apple Silicon | Notes |
|---|---|---|---|---|
| **SDXL 1.0 base** ← chosen | CreativeML Open RAIL++-M | ✅ Yes | ✅ MPS-mature | 6.94 GB; battle-tested; ecosystem of LoRAs/ControlNets/checkpoints |
| FLUX.1 [schnell] | Apache 2.0 | ✅ Yes (fully open) | ✅ MPS via diffusers | 12B params; better quality at 4 steps; less ComfyUI ecosystem polish |
| FLUX.1 [dev] | FLUX.1 [dev] Non-Commercial | ❌ **No** | ✅ runnable | Avoid for any commercial game |
| SD 3.5 Medium | Stability AI Community License | ⚠️ Free <$1M revenue | ✅ MPS | Revenue cap + registration required above $1M |

**SDXL stays the default** because the ComfyUI ecosystem (LoRAs, ControlNets, inpainting workflows) is most mature around it and the license is the cleanest for commercial use. FLUX schnell is a strong swap-in if you want fewer steps and don't need ControlNets.

---

## (c) In-editor AI plugin alternatives

The user asked about in-editor AI plugins as an alternative to MCP. Honest finding: **the MCP route (this installer's default) is the most actively-developed approach** as of mid-2026 because all major coding assistants (VS Code Copilot, Claude Code, Cursor, Codex) speak it natively. The classic in-editor alternatives:

- **godot-copilot** (third-party GDScript Copilot-style autocomplete) — works inside the Godot editor but does not have agent-mode tool use.
- **Godot AI Designer (Coding-Solo)** — the same author's in-editor plugin, also primarily code completion.
- Per-extension Godot AI plugins for cursor/Aider — they require running a separate process anyway.

If you want zero VS Code dependency and only inline code suggestions in the Godot editor, install godot-copilot from the Godot Asset Library. Otherwise, MCP (this installer) is strictly more capable.

---

## Hardware caveats (be honest)

- **macOS unified memory ≠ NVIDIA VRAM.** SDXL needs ~10–12 GB of working memory; an M2/M3 with 16 GB RAM works but everything else slows down. 24 GB+ is the comfortable floor.
- **MPS is still labeled "beta"** by PyTorch as of 2026. Most ops work; a few exotic ones fall back to CPU silently.
- **3D model generation on Apple Silicon is friction-heavy but possible** (see "3D asset generation — Apple Silicon options" below). Hunyuan3D-2 is non-commercial. Microsoft TRELLIS / TRELLIS.2 are CUDA + Linux only. The current honest Apple Silicon picks are **SF3D / Stable Fast 3D** (Stability Community License, experimental MPS, recommends 32 GB+) or **TripoSR** (MIT, smaller and simpler).
- **Audio**: Stable Audio 3 Small (music + SFX) runs **MLX-native on Apple Silicon** (no PyTorch). 19× realtime on M4 Pro, ~10× on M1. See "Audio generation — Apple Silicon options" below.

---

## 3D asset generation — Apple Silicon options

`bash install.sh` now auto-installs **SF3D (Stable Fast 3D)** by default. Pass `--skip-3d` if you want only the editor/2D stack.

| Model | License | Memory | MPS status | Quality | Notes |
|---|---|---|---|---|---|
| **SF3D** (Stable Fast 3D) ← chosen | Stability Community (<$1M free) | ~10 GB | ⚠️ experimental; requires `PYTORCH_ENABLE_MPS_FALLBACK=1` + OpenMP | Very good (UV unwrap + PBR) | Auto-installed. Tested by Stability on M1 Max 64 GB. Outputs UV-unwrapped PBR-ready meshes. |
| **TripoSR** (lightweight MIT alternative) | MIT | ~6 GB | ✅ with a light patch | Good | Simpler alternative if you want a smaller install or MIT-only licensing. |
| **TripoSG** | MIT | ~14 GB | ⚠️ via unmerged PR / community fork | SOTA (1.5B) | Use `rbourgeat/TripoSG-MacOS` fork |
| **Hunyuan3D-2** | Non-commercial ❌ | 6 GB shape / 16 GB texture | Shape: maybe / Texture: CUDA only | Excellent | **License blocks commercial use** |
| **Microsoft TRELLIS / TRELLIS.2** | MIT (code) | 16 GB NVIDIA | ❌ CUDA + Linux only | Excellent | Rent cloud GPU if you want it |
| **OpenAI Shap-E** | MIT | <4 GB | ✅ trivial patch | Low (2023 era) | Outdated; only for prototyping |

**Auto-installed by `bash install.sh`: SF3D.**

The installer clones SF3D into `${SF3D_DIR:-$HOME/stable-fast-3d}`, creates `${SF3D_DIR}/venv`, installs PyTorch plus `requirements.txt` and `requirements-demo.txt`, installs `libomp` for macOS OpenMP support, and runs an MPS smoke test against one of the bundled `demo_files/examples/` images.

SF3D's weights live at the gated Hugging Face repo `stabilityai/stable-fast-3d`. Accept the license first, then run `huggingface-cli login` inside the SF3D venv if the smoke test warns about missing access.

```bash
# Generate a UV-unwrapped textured mesh from a single image
SF3D_DIR="${SF3D_DIR:-$HOME/stable-fast-3d}"
cd "${SF3D_DIR}"
PYTORCH_ENABLE_MPS_FALLBACK=1 "${SF3D_DIR}/venv/bin/python" run.py input.png --output-dir output/ --device mps
```

Known upstream caveats: issue #37 reports dark textures on some MPS runs, and issue #54 tracks a `gpytoolbox` wheel build failure on some environments.

If you need higher quality than the default Mac-friendly path, move up to Microsoft TRELLIS.2 or Hunyuan3D-2 on an NVIDIA box or cloud GPU. If you instead need a lighter MIT-only fallback, use TripoSR.

---

## Audio generation — Apple Silicon options

| Model | License | Apple Silicon | Max duration | Notes |
|---|---|---|---|---|
| **Stable Audio 3 Small (music + SFX)** | Stability Community (<$1M free) | ✅ **MLX-native** | 120 s stereo 44.1 kHz | 19× realtime on M4 Pro / ~10× on M1. Free MLX weights (no HF gate). |
| **Stable Audio Open 1.0** | Stability Community | ⚠️ CPU only | 47 s stereo 44.1 kHz | Free HF form-acceptance required |
| **Stable Audio Open Small** | Stability Community | ✅ Arm CPU optimized | 11 s stereo 44.1 kHz | Pingpong sampler, 8 steps |
| **Meta MusicGen** | CC-BY-NC-4.0 ❌ | ⚠️ MPS via Transformers | 30 s mono 32 kHz | **Non-commercial only** — do not ship in games |
| **Suno Bark** | MIT ✅ | ⚠️ MPS via Transformers | 13 s mono 24 kHz | TTS + nonverbal — not music |

**Auto-installed by `bash install.sh`: Stable Audio 3 Small via MLX.**

The installer clones `${STABLE_AUDIO_DIR:-$HOME/stable-audio-3}`, runs the upstream `optimized/mlx/bootstrap.sh`, and leaves the `sa3` CLI at `${STABLE_AUDIO_DIR}/optimized/mlx/sa3`. It also warns about the Stability AI Community License.

```bash
# Generate a 30 s music loop
STABLE_AUDIO_DIR="${STABLE_AUDIO_DIR:-$HOME/stable-audio-3}"
"${STABLE_AUDIO_DIR}/optimized/mlx/sa3" --prompt "lo-fi hip hop beat, 90 BPM, cozy rainy day" \
    --dit sm-music --decoder same-s --seconds 30 -o bgm_loop.wav

# Generate a sound effect
"${STABLE_AUDIO_DIR}/optimized/mlx/sa3" --prompt "sword impact on metal shield, medieval battle" \
    --dit sm-sfx --decoder same-s --seconds 3 -o sword_hit.wav
```

For TTS / voice-over (MIT, commercial-safe):

```bash
pip install transformers scipy
python3 -c '
from transformers import pipeline
import scipy.io.wavfile
tts = pipeline("text-to-speech", "suno/bark", device="mps")
out = tts("Hello adventurer! [laughs]", forward_params={"do_sample": True})
scipy.io.wavfile.write("voice.wav", out["sampling_rate"], out["audio"][0])
'
```

---

## Licensing caveats — read before shipping a commercial game

- **SDXL 1.0 base** — CreativeML Open RAIL++-M: commercial use allowed, content restrictions (no CSAM, no harmful deepfakes, etc.) apply.
- **FLUX.1 [schnell]** — Apache 2.0: fully open, commercial-safe.
- **FLUX.1 [dev]** — **Non-commercial only**. Do not ship outputs in a commercial game.
- **SD 3.5 / 3.5 Medium / SD 3** — Stability Community License: free under $1M annual revenue, **registration required**, separate enterprise license needed above $1M.
- **Stable Audio 3 / Stable Audio Open / Stable Audio Open Small** — Stability Community License: free under $1M annual revenue, **registration required** at https://stability.ai/community-license.
- **MusicGen (Meta)** — CC-BY-NC-4.0, **non-commercial only** — do not ship in games.
- **Hunyuan3D-2** — Tencent Hunyuan Non-Commercial License: **non-commercial only**. Do not use in a commercial game.
- **Hunyuan3D-2.1** — Tencent Hunyuan 3D 2.1 Community License: free under 1M MAU, **does not apply in EU / UK / South Korea** (hard legal blocker for studios in those territories).
- **SF3D / Stable Fast 3D** — Stability Community License (same family as Stable Audio 3 Small): free for individuals and organizations under $1M annual revenue; enterprise commercial license required above that threshold.
- **TripoSR, TripoSG, Microsoft TRELLIS, Suno Bark** — MIT (verify weights license separately on HuggingFace when logged in).
- **All Godot-related software** — MIT.

If your game is commercial, default to **SDXL** or **FLUX schnell** for 2D, **SF3D** for 3D if the Stability Community License fits your use case (free under $1M annual revenue), or **TripoSR** if you need an MIT fallback; use **Stable Audio 3 Small** for audio (with registration). Avoid FLUX dev, MusicGen, and Hunyuan3D-2.

---

## Windows support: coming soon

Windows is intentionally stubbed in this release. The installer detects the platform and refuses to run on non-macOS, pointing at this section. The architecture already isolates per-OS logic in `scripts/install_macos.sh` vs `scripts/install_windows.sh`, so Windows port work is mostly mechanical:

- Replace `brew` with **`winget`** or **`choco`** (the Godot cask becomes `winget install GodotEngine.GodotEngine.Mono`; check the current package id closer to release).
- Replace the macOS Xcode CLT prompt with a Visual Studio Build Tools check.
- Use the official Windows ComfyUI portable release or the same `git clone + venv + pip` path.
- Confirm the `code` CLI is on PATH after VS Code install (Windows installer offers this as a checkbox).
- PyTorch on Windows: use the CUDA wheel index if NVIDIA, otherwise CPU.

Track progress: open an issue in this repo with the label `windows-support`.

---

## Troubleshooting

| Symptom | Fix |
|---|---|
| `brew: command not found` after install | `eval "$(/opt/homebrew/bin/brew shellenv)"` then add the same line to `~/.zprofile`. |
| `godot-mono: command not found` | Restart your shell. The brew shim landed in `/opt/homebrew/bin` but your current shell predates it. |
| VS Code extensions install fails with `code: command not found` | Open VS Code → Cmd+Shift+P → *Shell Command: Install 'code' command in PATH*. |
| Godot AI server shows red in *MCP: List Servers* | The Godot editor needs to be open with the *Godot AI* plugin enabled (Project → Project Settings → Plugins). |
| ComfyUI crashes on launch with MPS errors | Set `PYTORCH_ENABLE_MPS_FALLBACK=1` in your shell, or pass `--cpu` to `python main.py`. |
| `xattr: [Errno 1] Operation not permitted: 'Godot_mono.app'` | Run with `sudo`, or move the app to `/Applications` first. |

---

## Project file structure

```
shadowkiller/
├── install.sh                      # entrypoint
├── README.md                       # this file
├── .vscode/
│   └── mcp.json                    # MCP wiring under the verified "servers" root key
├── .github/
│   └── copilot-instructions.md     # Godot 4 / GDScript / C# conventions
├── project.godot                   # minimal Godot 4.6 project
└── scripts/
    ├── lib_log.sh                  # logging + Y/N prompt + brew/extension presence helpers
    ├── detect_platform.sh          # OS+arch detection + dispatch
    ├── install_macos.sh            # macOS orchestrator
    ├── install_windows.sh          # stub (exits with the friendly message)
    ├── install_brew.sh             # Homebrew bootstrap (prompts first)
    ├── install_godot.sh            # godot-mono cask
    ├── install_vscode.sh           # VS Code + 2 marketplace extensions (Copilot is built-in in 1.124+)
    ├── install_mcp.sh              # uv, hi-godot clone, addon copy, mcp.json
    ├── install_comfyui.sh          # clone, venv, PyTorch, requirements, Manager
    ├── download_models.sh          # SDXL with prompt + --skip-models
    ├── install_sf3d.sh             # SF3D clone, venv, deps, smoke test
    ├── install_stable_audio.sh     # Stable Audio 3 clone + upstream MLX bootstrap
    ├── write_configs.sh            # copilot-instructions.md + project.godot
    └── doctor.sh                   # pass/fail verification table
```

---

## Citations — every URL the installer relies on

Pulled live via web fetches / `gh api` on **2026-06-15**.

**Godot:**
- Download (macOS .NET): `https://godotengine.org/download/macos/`
- Release tag 4.6.3: `https://github.com/godotengine/godot/releases/tag/4.6.3-stable`
- Homebrew cask: `https://formulae.brew.sh/cask/godot-mono`
- C# basics docs: `https://docs.godotengine.org/en/stable/tutorials/scripting/c_sharp/c_sharp_basics.html`
- macOS Gatekeeper / xattr: `https://docs.godotengine.org/en/stable/tutorials/export/running_on_macos.html`

**ComfyUI:**
- Repo (current canonical): `https://github.com/Comfy-Org/ComfyUI`
- Manager: `https://github.com/Comfy-Org/ComfyUI-Manager`
- Apple Developer PyTorch (MPS): `https://developer.apple.com/metal/pytorch/`
- PyTorch install: `https://pytorch.org/get-started/locally/`

**VS Code + Copilot:**
- MCP docs: `https://code.visualstudio.com/docs/agent-customization/mcp-servers`
- MCP config reference: `https://code.visualstudio.com/docs/agents/reference/mcp-configuration`
- Agent mode GA (v1.99 release notes): `https://code.visualstudio.com/updates/v1_99`
- Latest stable (v1.124, June 10 2026): `https://code.visualstudio.com/updates/v1_124`
- CLI reference: `https://code.visualstudio.com/docs/configure/command-line`
- Extension IDs (live Marketplace):
  - `https://marketplace.visualstudio.com/items?itemName=GitHub.copilot`
  - `https://marketplace.visualstudio.com/items?itemName=GitHub.copilot-chat`
  - `https://marketplace.visualstudio.com/items?itemName=geequlim.godot-tools` (note: `godotengine.godot-tools` 404s — `geequlim.godot-tools` is the only valid ID)
  - `https://marketplace.visualstudio.com/items?itemName=ms-dotnettools.csdevkit`

**MCP servers (compared):**
- `https://github.com/hi-godot/godot-ai`
- `https://github.com/Coding-Solo/godot-mcp`
- `https://github.com/tomyud1/godot-mcp`
- `https://github.com/mkdevkit/godot-mcp`
- `https://github.com/tugcantopaloglu/godot-mcp`
- `https://github.com/salvo10f/godotiq`
- `https://github.com/ee0pdt/Godot-MCP`

**Models:**
- SDXL model card: `https://huggingface.co/stabilityai/stable-diffusion-xl-base-1.0`
- SDXL license: `https://huggingface.co/stabilityai/stable-diffusion-xl-base-1.0/blob/main/LICENSE.md`
- FLUX schnell: `https://huggingface.co/black-forest-labs/FLUX.1-schnell`
- FLUX dev (non-commercial): `https://huggingface.co/black-forest-labs/FLUX.1-dev`
- SD 3.5 Medium: `https://huggingface.co/stabilityai/stable-diffusion-3.5-medium`

**3D options:**
- SF3D / Stable Fast 3D (repo): `https://github.com/Stability-AI/stable-fast-3d`
- SF3D model card / gated weights: `https://huggingface.co/stabilityai/stable-fast-3d`
- SF3D MPS OpenMP note: `https://mac.r-project.org/openmp/`
- SF3D known issue #37 (dark MPS textures): `https://github.com/Stability-AI/stable-fast-3d/issues/37`
- SF3D known issue #54 (gpytoolbox wheel failure): `https://github.com/Stability-AI/stable-fast-3d/issues/54`
- TripoSR (MIT simpler alternative): `https://github.com/VAST-AI-Research/TripoSR`
- TripoSG (MIT, MacOS community fork): `https://github.com/rbourgeat/TripoSG-MacOS`
- Hunyuan3D-2 (non-commercial): `https://github.com/Tencent-Hunyuan/Hunyuan3D-2`
- Hunyuan3D-2.1 (community license): `https://github.com/Tencent-Hunyuan/Hunyuan3D-2.1`
- Microsoft TRELLIS / TRELLIS.2 (CUDA + Linux only): `https://github.com/microsoft/TRELLIS` / `https://github.com/microsoft/TRELLIS.2`

**Audio options:**
- Stable Audio 3 (repo + benchmarks): `https://github.com/Stability-AI/stable-audio-3`
- Stable Audio 3 Small Music: `https://huggingface.co/stabilityai/stable-audio-3-small-music`
- Stable Audio 3 Small SFX: `https://huggingface.co/stabilityai/stable-audio-3-small-sfx`
- Stable Audio 3 Optimized (MLX weights, ungated): `https://huggingface.co/stabilityai/stable-audio-3-optimized`
- Stable Audio Open 1.0: `https://huggingface.co/stabilityai/stable-audio-open-1.0`
- Stable Audio Open Small (Arm-optimized): `https://huggingface.co/stabilityai/stable-audio-open-small`
- Meta MusicGen (CC-BY-NC): `https://huggingface.co/facebook/musicgen-small`
- Suno Bark (MIT): `https://huggingface.co/suno/bark`
- Stability AI Community License: `https://stability.ai/community-license-agreement`

---

## License

This installer scaffold is MIT. The software it installs carries its own licenses (Godot: MIT, VS Code: Microsoft, ComfyUI: GPL-3.0, model checkpoints: per the table above). Read each before shipping a commercial game.
