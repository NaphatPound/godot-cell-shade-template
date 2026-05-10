---
title: Build Plan — Cel-Shade Souls-Like Zombie Game
type: plan
created: 2026-05-10
tags: [godot, plan, cel-shade, souls-like]
related: [info.md, logs.md]
---

# plan.md — Implementation Plan

This plan turns `info.md` into concrete buildable steps. The Godot project lives in `G:\game-godot-template\cell-shade-template\game\`. Every step lists files touched and an exit check.

> Convention used throughout: every relative path is relative to the **project root** (`game/`) inside the vault, i.e. the folder containing `project.godot`.

---

## Phase 0 — Project bootstrap *(Task #3)*

**Goal:** an openable Godot 4.3 project at `game/`, identical in *behavior* to the starter template, but using Arrisa (`character00.fbx`) as the player.

### 0.1 Copy starter template

| From | To |
|---|---|
| `C:\Users\napha\Downloads\GeneratedCharacterTemplate\*` | `game\*` |

### 0.2 Add Arrisa as the player model

1. Copy `model\character00.fbx` → `game\assets\models\character00.fbx`.
2. Edit `game\character_config.json`: change `"model_path"` to `"res://assets/models/character00.fbx"`.
3. Mixamo's Maria PNG textures (`Maria J J Ong_*.png`) become unused — leave them, the importer ignores them.

### 0.3 Wire input map for souls-like

Append to `game\project.godot` `[input]` block:
- `dodge` — bound to `Shift` *(reuse, dodge is a tap; sprint becomes hold-Shift)* OR new key `Ctrl`. **Decision:** make `dodge` = `Space` is taken by jump. Use **right-mouse-button** + **Ctrl**.
- `lock_on` — `Tab` (keyboard) / `R3` (controller) — V1: keyboard only.
- `interact` — `E`.

### 0.4 Sanity launch

- Run `godot --path game --headless --quit` once. Expected output: zero errors, project boots.

**Exit check:** `game/project.godot` exists, `godot --headless --quit` returns 0 in DEBUG.

---

## Phase 1 — Cel-shade renderer *(Task #4)*

**Goal:** Arrisa and the world render with banded shading + black outlines.

### 1.1 Shaders

Create:
- `game\shaders\cel_shade.gdshader` — `spatial`, custom-lit; banded N·L (3 steps), rim term, albedo texture sampler, exposed `shadow_color`, `mid_color`, `lit_color`, `rim_strength`, `rim_power`.
- `game\shaders\outline.gdshader` — `spatial`, `cull_front`, NORMAL-extruded vertex, fragment writes `outline_color` (black). Uniform `outline_thickness`.

### 1.2 Material resources

- `game\materials\cel_shade_default.tres` — ShaderMaterial wrapping `cel_shade.gdshader`.
- `game\materials\outline_default.tres` — ShaderMaterial wrapping `outline.gdshader`.

### 1.3 Apply via runtime helper

`game\scripts\cel_shade_applier.gd` (autoload-free Node):
- Walks the children of a Node3D, finds every `MeshInstance3D` with a `Skeleton3D` parent or geometry mesh.
- For each MeshInstance3D:
  - Replace `material_override` with `cel_shade_default.tres` (preserving the original albedo texture by sampling the existing material's `albedo_texture` and writing it into a duplicated ShaderMaterial).
  - Add a sibling `MeshInstance3D` with the same mesh + `outline_default.tres`.
- Called from `data_loader.gd` after the model is instantiated, and from each zombie's `_ready`.

### 1.4 Environment tuning

Edit `Main.tscn`'s WorldEnvironment:
- `tonemap_mode = LINEAR` (cel shading is unshaded, do not roll its output through Filmic).
- `glow_enabled = false`, `ssao_enabled = false`.
- `ambient_light_energy = 0.25` (rim term will provide most of the "fill").

**Exit check:** running the project shows Arrisa with visible black outline and ≤3 lighting bands across her body.

---

## Phase 2 — Zombies *(Task #5, part A)*

**Goal:** a single `Zombie.tscn` that can be configured by FBX path + role, walks, attacks, dies.

### 2.1 Asset preparation

For each zombie FBX in `G:\game-godot-template\zombie-asset-template\model\zombie\`:
1. Copy into `game\assets\zombies\<file>.fbx`.
2. Open Godot once so the importer generates `.import` siblings (this is what makes them loadable as PackedScene).

### 2.2 Zombie scene

`game\scenes\Zombie.tscn`:
- Root: `CharacterBody3D` with `zombie.gd` script.
- `CollisionShape3D` (capsule, 0.4 r × 1.7 h).
- `ModelContainer: Node3D` (offset y=-0.85).
- `NavigationAgent3D` for pathing.
- `DamageHitbox: Area3D` (forward box, only active during attack window).
- `Hurtbox: Area3D` (capsule covering the model — collides with player's hitbox).

### 2.3 zombie.gd FSM

States:
- `IDLE` — anim "idle", no movement.
- `CHASE` — NavigationAgent3D towards player; anim "walk" or "run".
- `ATTACK` — face player, play attack anim, enable `DamageHitbox` for the active window, `cooldown=1.5s`.
- `HIT` — short stun (0.25 s) on receiving damage.
- `DEAD` — anim "death" if available, else fall-over via gravity, freed after 3 s.

Public:
- `take_damage(amount: int) -> void` — subtract from HP, push to HIT; if HP ≤ 0 → DEAD and emit `died`.

Config:
- `@export var hp := 60`
- `@export var damage := 15`
- `@export var move_speed := 2.5`
- `@export var aggro_range := 15.0`
- `@export var attack_range := 1.6`

### 2.4 Reuse `data_loader.gd` pattern

Each zombie FBX ships its own embedded animations — the loader just reads the imported `AnimationPlayer` directly without an external config. Add `zombie_data_loader.gd` (small variant) that:
- Reads the AnimationPlayer from the instantiated FBX scene.
- Maps `idle`, `walk`, `attack`, `death` from a fixed list of likely Mixamo names (`"Zombie Idle"`, `"Walking"`, `"Zombie Attack"`, `"Dying"`) — falls back to first-found if a role's preferred clip is missing.

**Exit check:** spawn a single zombie next to Arrisa in `Main.tscn`. It walks toward her and damages her on contact.

---

## Phase 3 — Player combat upgrades *(Task #5, part B)*

**Goal:** stamina, dodge, lock-on, take-damage on the player side.

### 3.1 Stats / damage

Extend `player_controller.gd`:
- `var hp := 100`, `var stamina := 100.0`.
- `func take_damage(amount: int)` — subtract HP, brief flash via shader uniform, emit `died` when HP ≤ 0.
- Player has its own `Hurtbox: Area3D` (capsule) added to `Player.tscn`. `body_entered` from the zombie's `DamageHitbox` triggers `take_damage`.

### 3.2 Stamina

- Drain on attack (-25), dodge (-30), sprint (-20/s).
- Regen 25/s after 0.6 s of no drain.
- Block actions when current < cost.

### 3.3 Dodge

- Input `dodge`. On press: if grounded and stamina ≥ 30 →
  - Capture current `direction` (or facing if no input).
  - Lerp `velocity` toward dodge_dir × `DODGE_SPEED` (12.0) for `DODGE_DURATION` (0.35 s).
  - Set `is_invincible = true` for `IFRAME_DURATION` (0.25 s); player's hurtbox `set_deferred("monitorable", false)` then back true.
  - Optionally play `Jumping.fbx` as stand-in for dodge (no dodge clip available). V2: a real dodge clip.

### 3.4 Lock-on

`game\scripts\lockon_controller.gd`, attached to a `Node` under `Player`:
- `lock_on` action → toggles target. Find nearest `Zombie` whose hurtbox is in a 12 m × 60° forward cone.
- While locked: camera and character yaw track toward target; reticle `Sprite3D` parented to target.
- Released on target death or distance > 14 m.

### 3.5 Resolve meter

- `var resolve := 0`, max 5.
- +1 on landed hit (from `combat_manager` when hitbox overlaps a `Zombie` hurtbox).
- +1 on iframe-overlap with zombie damage hitbox (perfect dodge).
- At 5: next attack is heavy (damage × 1.5; combat_manager re-uses same anim, scales hitbox extents 1.2×). Drain to 0.

**Exit check:** in editor: Arrisa can dodge through a zombie attack (no damage), takes damage on contact otherwise, attacks kill zombies after a few hits, and a 5-pip resolve heavy attack one-shots a basic zombie.

---

## Phase 4 — Arena scene *(Task #6)*

**Goal:** a playable arena: ground, walls, decoration, branch checkpoint, zombie spawners, HUD.

### 4.1 Geometry

- Replace placeholder ground/dummy in `Main.tscn` with `Arena.tscn`:
  - Ground tiles (`ground.fbx`) tiled 4×4.
  - Wall ring built from `wall.fbx`, `wall corner.fbx` (square arena, ~30 m side).
  - Pillars (`pillar.fbx`) at corners.
  - One central glowing prop = the **Branch**.
- Apply cel-shade material to all environment meshes via the same `cel_shade_applier.gd`.

### 4.2 Branch checkpoint

`game\scripts\branch.gd` on a StaticBody3D with `interact_area: Area3D`:
- `interact_area.body_entered`: prompt "Press E to rest" via HUD signal.
- On `interact` press while overlapping: emit `rested` →
  - `Player.hp = 100`, `stamina = 100`, `resolve = 0`.
  - Spawner `respawn_all()`.

### 4.3 Spawners

`game\scripts\zombie_spawner.gd`:
- `@export var zombie_scene: PackedScene`
- `@export var zombie_fbx_path: String`
- `@export var spawn_points: Array[Marker3D]`
- On `_ready` and on `respawn()`: instantiate `Zombie.tscn`, assign FBX path, place at random spawn point.

`Arena.tscn` has 4 `Marker3D` spawn points and 4 spawners (different zombie variants: Zombiegirl, Yaku, Survivor, Pumpkinhulk).

### 4.4 HUD

`game\scenes\HUD.tscn` (CanvasLayer):
- `HPBar: ProgressBar`
- `StaminaBar: ProgressBar`
- `ResolvePips: HBoxContainer` of 5 `TextureRect`s
- `InteractPrompt: Label` (hidden by default)
- `LockOnReticle: TextureRect` — shown when locked, world-space-projected.

`hud.gd` listens to player signals: `hp_changed`, `stamina_changed`, `resolve_changed`, `prompt_shown`, `prompt_hidden`, `target_locked(target)`, `target_unlocked`.

**Exit check:** start the project, walk into the arena, four zombies path toward you, you can fight, die, or rest at the Branch to reset.

---

## Phase 5 — DEBUG runs and bug fixing *(Task #7)*

**Goal:** zero errors at boot, no missing-resource warnings, gameplay loop is completable.

### 5.1 Headless smoke test

```powershell
godot --path "G:\game-godot-template\cell-shade-template\game" --headless --quit-after 100
```
Captures load errors and shader compile errors without GUI.

### 5.2 Editor DEBUG run

```powershell
godot --path "G:\game-godot-template\cell-shade-template\game" --debug
```
Visual confirmation. Watch for:
- Shader compile warnings (Forward+ vs. Compatibility differences).
- NavigationServer warnings (rebake).
- Animation library "missing animation" warnings.

### 5.3 Logging discipline

Every distinct bug found gets one entry in `logs.md` with: ISO timestamp, area (shader/combat/AI/import/export), reproduction, root cause, fix commit hash or file:line.

**Exit check:** `--headless --quit-after 100` exits 0 with no `ERROR:` lines.

---

## Phase 6 — Web build & localhost *(Task #8)*

**Goal:** the same game playable in a browser.

### 6.1 Export template install

```powershell
godot --headless --install-export-templates
```
(or: download templates matching engine version into `%APPDATA%\Godot\export_templates\<version>`).

### 6.2 Export preset

`game\export_presets.cfg` declares a Web preset with:
- `export_path = "../web_build/index.html"`
- `variant/extensions_support = false`
- `variant/thread_support = false` *(single-threaded — works under plain `http.server`)*
- `html/canvas_resize_policy = 2` (adaptive)
- Custom HTML template = default.

### 6.3 Build

```powershell
godot --headless --path "game" --export-release "Web" "../web_build/index.html"
```

### 6.4 Serve

```powershell
python -m http.server 8060 --directory "G:\game-godot-template\cell-shade-template\web_build"
```
Browser → `http://localhost:8060/`.

**Exit check:** the loading bar fills, the arena renders, WASD moves Arrisa, attack lands on a zombie.

---

## Phase 7 — Tests + logs *(Task #9)*

### 7.1 Lightweight tests

We do **not** add GUT (heavy for this scope). Instead, two scripts under `game\tests\`:
- `test_data_loader.gd` — boot a headless scene, ensure animations from each FBX get loaded into the player's library and `play_role("idle")` returns true.
- `test_zombie_fsm.gd` — instantiate a zombie, simulate `take_damage(999)`, assert it transitions to DEAD within 1 frame.

Run via `godot --headless --script tests/test_<name>.gd`. Each script returns exit code 0 on pass, prints a single PASS/FAIL line.

### 7.2 logs.md

Initialize with a header + skeleton table; append rows during Phase 5–6 and any post-launch fix.

**Exit check:** both test scripts exit 0 on a clean checkout. `logs.md` exists and has at least one real entry from the build process.

---

## Task → phase mapping

| Task | Phase | File outputs |
|---|---|---|
| #3 Bootstrap | 0 | `game/`, `character_config.json`, models copied |
| #4 Cel-shade | 1 | `shaders/`, `materials/`, `cel_shade_applier.gd`, env tuning |
| #5 Combat | 2 + 3 | `Zombie.tscn`, `zombie.gd`, player upgrades, `lockon_controller.gd` |
| #6 Arena | 4 | `Arena.tscn`, `branch.gd`, `zombie_spawner.gd`, `HUD.tscn`, `hud.gd` |
| #7 DEBUG | 5 | bug fixes recorded in `logs.md` |
| #8 Web | 6 | `export_presets.cfg`, `web_build/` |
| #9 Tests + logs | 7 | `tests/test_*.gd`, `logs.md` |

## Out-of-scope (V1.1+ candidates)

- Real dodge animation, second attack combo step.
- Resolve-fueled spell from left-hand mechanism (AI LIMIT homage).
- A boss zombie (`Pumpkinhulk` becomes a brute mini-boss).
- Multiple arenas + transitions.
- Save/load.
