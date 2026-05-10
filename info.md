---
title: AI LIMIT — Reference & Design Brief
type: research
created: 2026-05-10
tags: [godot, cel-shade, souls-like, anime, zombie, design]
---

# info.md — AI LIMIT inspired Cel-Shade Souls-Like (Godot 4.x)

> Source: https://store.steampowered.com/app/2407270/AI_LIMIT/

## 1. Reference summary — *AI LIMIT*

| Pillar | Notes |
|---|---|
| **Genre** | Action RPG / Souls-like, single-player, third-person, semi-open dungeon crawl |
| **Setting** | Post-apocalyptic sci-fi anime; the last human city *Havenswell*, ruined by "Mud" — a substance that spawns monsters |
| **Protagonist** | *Arrisa*, an immortal "Blader" — a synthetic life form with respawn/Branch mechanic (bonfire analog) |
| **Combat loop** | Stamina-driven melee; *Sync Rate* meter that fills with brave attack + wise defense, fueling spells from a left-hand mechanism |
| **Mobility** | Dodge-roll, sprint, jump, lock-on |
| **Weapons** | Mix-and-match, large variety; cosmetic/transmog separation |
| **Enemies** | Degraded warriors (zombie-class), aerial blade machines, colossi/bosses |
| **Aesthetic** | Anime cel-shaded, banded shading, strong rim/outlines, painterly skies, eerie ruins |
| **Camera** | Standard action-RPG over-the-shoulder, soft auto-follow, lock-on snap |

## 2. Pillars we will adopt

1. **Anime cel-shade visual identity** — banded N·L lighting, hard rim term, inverted-hull outlines, desaturated environment vs. saturated character.
2. **Souls-like combat tempo** — committed melee swings, stamina governance, dodge i-frames, lock-on.
3. **Sync Rate echo** — a secondary "Resolve" meter that builds on hits/dodges and lets the player perform a heavier finisher.
4. **Bonfire/Branch loop** — checkpoint that restores HP/stamina and respawns enemies. (V1: single arena + one Branch.)
5. **Anime zombie reskin** — replace AI LIMIT's degraded-warrior class with our zombie pack. Gameplay role identical: melee shamblers, runners, brutes.

## 3. What we are NOT building (V1 scope)

- No open world. Single arena scene first.
- No spell system / left-hand mechanism — combat is melee + dodge + lock-on only.
- No equipment loadout UI, no inventory, no quests, no NPCs.
- No bosses in V1; focus on polished 1-vs-many zombie combat.
- No save/load. Branch (checkpoint) only resets HP and respawns enemies in-session.

## 4. Available assets (input to plan.md)

### Main character (player)
- `./model/character00.fbx` — anime-style protagonist (the "Arrisa" stand-in).

### Animations (from starter template, Mixamo, +Z facing)
- `Idle.fbx`, `Walking.fbx`, `Fast Run.fbx`, `Jumping.fbx`, `Standing Melee Attack Horizontal.fbx`
- Roles already wired in `character_config.json`: idle / walk / run / jump / attack_1
- A hitbox is pre-authored for the attack animation (frames 23–30, attached to right hand).

### Zombies (`G:\game-godot-template\zombie-asset-template\model\zombie\*.fbx`)
- `Zombiegirl W Kurniawan.fbx` — light melee
- `Yaku J Ignite.fbx` — runner
- `Survivor A Lusth.fbx` — runner / mid
- `Warzombie F Pedroso.fbx` — armored
- `Skeletonzombie T Avelange.fbx` — fragile
- `Parasite L Starkie.fbx` — exploder concept
- `Pumpkinhulk L Shaw.fbx` — heavy / brute
- `copzombie_l_actisdato.fbx` — uniformed melee

These FBX files come **with embedded skeletal animations from Mixamo** (each rig ships its own attack/idle/walk). We extract per-zombie clips at import time the same way `data_loader.gd` already does for the player.

### Modular environment (`G:\game-godot-template\zombie-asset-template\Free 3D Modular Game Assets For Prototyping\Pieces\*.fbx`)
- Ground tiles, walls, corners, ramps, stairs, pillars, fences, doors — enough to box in an arena.
- Plus `rock`, `tree` folders in the asset root.

### Animation libraries
- `Universal Animation Library [Source]` and `Universal Animation Library 2 [Source]` — Blender source files; not consumed in V1 (the FBX clips already cover us).

## 5. Starter template — what we inherit

`C:\Users\napha\Downloads\GeneratedCharacterTemplate` is a Godot 4.3 Forward+ project with:
- `player_controller.gd` — CharacterBody3D, WASD/space/shift/LMB input map, stamina-less for now, lerped yaw, attack interlock.
- `data_loader.gd` — config-driven model + animation library loader (drops every animation FBX into the player's default library by file stem, plays the role mapped in `character_config.json`).
- `combat_manager.gd` — bone-attached `Area3D` hitbox, time-windowed activation (`start_time_sec`/`end_time_sec`) keyed off the attack clip.
- `Player.tscn`, `Main.tscn` (player + ground + target dummy).

We keep this contract intact and **extend** rather than replace.

## 6. Cel-shade rendering plan (Godot 4.x)

Two-layer approach standard in anime-style Godot pipelines:

1. **Surface shader (banded lighting)**
   - Custom `shader_type spatial; render_mode unshaded;`
   - Read `LIGHT_DIRECTION`, compute `NdotL`, quantize to N bands (3 levels: shadow / mid / lit) via `smoothstep` thresholds.
   - Shadow ramp tinted toward cool blue, lit toward warm; rim term `pow(1.0 - dot(N,V), p)` added on top for character pop.
   - Albedo from base texture; specular suppressed.

2. **Outlines**
   - Inverted-hull pass: duplicate mesh, scale along normal by `outline_thickness`, render front-face culled, color `BLACK`.
   - Cheap, robust on skinned meshes; thickness scales with depth so distant outlines don't fatten.

3. **Environment**
   - `WorldEnvironment` with low-saturation sky, slight fog, tonemap=Filmic, glow off, SSAO off (cel art conflicts with PBR effects).
   - Single `DirectionalLight3D` is the cel shader's input; secondary fill is unused (cel breaks with multiple key lights).

## 7. Combat design (V1)

| System | Behavior |
|---|---|
| **Stamina** | 100 max, regen 25/s after 0.6 s grace. Attack -25, dodge -30, sprint drains 20/s. |
| **Player melee** | Single light attack (existing clip); window-based hitbox already authored; combo = re-press during 0.3 s recovery for second swing variant (V2). |
| **Dodge** | New input `dodge` (Shift+direction or RMB). 0.4 s i-frame, fixed-distance burst, cancels into idle. |
| **Lock-on** | Tab toggles nearest enemy in front cone within 12 m; camera/character orbit target. |
| **Resolve / Sync echo** | +1 per landed hit, +1 per dodge through attack. At 5 → next attack is "heavy" (1.5× damage, knockdown). |
| **Damage** | Player hit: 20 dmg. Zombie hit: 15 dmg. Player HP 100. |
| **Zombie AI** | FSM: Idle → Aware (sees player) → Chase → Attack (in range) → Hit → Dead. NavigationAgent3D for pathing. |
| **Branch (checkpoint)** | Glowing pillar in arena. Interact (E) to rest: HP/stamina full, all zombies respawn. |

## 8. Visual / UX targets

- 60 FPS at 1080p in editor; web build target 60 FPS at 720p.
- Color palette: cool grey environment, saturated key colors on Arrisa (red/black) and zombies (sickly green/violet) for figure-ground readability.
- HUD (top-left): HP bar, stamina bar, resolve pips, lock-on reticle in world space.

## 9. Web export constraints (Godot 4.3)

- Export preset: **Web** (HTML5). Uses `gdscript`, no C# (Mono web is unsupported).
- COOP/COEP headers required for threads — Python's `http.server` doesn't send them, so **single-threaded export** is the safest default.
- Output served from `web_build/` on `http://localhost:8060/`.

## 10. Risks & open questions

- FBX import in Godot 4.3 needs the FBX2glTF binary configured, OR we batch-convert FBX→GLB up front.
- Zombie FBX rigs are **not** Mixamo-uniform — bone names may differ per file; player's bone-attachment system (`mixamorig:RightHandThumb4`) won't apply. Acceptable: zombies don't need bone-attached hitboxes; their attack hitbox is a static forward box on the `Zombie` root.
- Cel shader + Godot 4.3 Forward+ is fine on desktop; on Web (Compatibility renderer) we may need to fall back to GLES-friendly shader code. Plan: write the shader against `render_mode unshaded` + custom lighting so it works in both renderers.

## 11. Acceptance — V1 is done when…

1. Project opens in Godot 4.3 with zero errors.
2. Player walks/runs/jumps/attacks with cel-shaded outlines visible.
3. At least 3 zombies spawn, chase, attack the player; can be killed.
4. Player can die and Branch resets the arena.
5. Web build runs in the browser at `http://localhost:8060/` at ≥30 FPS.
6. `logs.md` records every bug-fix iteration along the way.
