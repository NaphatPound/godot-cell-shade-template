---
title: Build & Bug Log
type: log
created: 2026-05-10
tags: [godot, log, debug]
related: [info.md, plan.md]
---

# logs.md — Build, Bugs, Features

Format: each entry is dated `YYYY-MM-DD HH:MM`, tagged with phase + area, with **Repro** / **Root cause** / **Fix** / **Files** lines. Newest entries on top.

---

## 2026-05-10 — loop iter 50 — daily streak mult, perfect mirror, apotheosis

### LOG-0198 [loop50/scene] Apotheosis.tscn — capstone celebration arena (50th map)

- **Action:** 36 m gold-drenched arena (radius 18) with THREE concentric rings (inner r=3.3, mid r=9.4, outer r=18.0) — the layout itself reads as ceremonial. Massive central OmniLight (color `(1.50, 1.10, 0.45)`, energy 2.4, range 24) bathes everything in gold. Spawns ULTIMATE Pumpkinhulk boss (HP 720, DMG 42, outline 0.038) at center + 4 PerfectMirrorZombies at the corner ±12 marker pads. RelicShrine at south edge as a strategic "do I bait Wrath now or later?" decision before engaging. Branch + portal at opposite west/east edges. Tier `ultimate` (1.30×/1.25×/1.70×). Speedrun target 200 s.
- **Why:** the 50-iteration milestone needed a map that pulls every recent system together — Perfect Mirror tests heavy/charge mastery, the boss tests slam/parry rotation, the central shrine forces a buff-management decision, the gold ringed floor matches the Bastion outfit aesthetic so reaching it for the first time wearing Bastion feels visually earned.
- **Files:** new `scenes/Apotheosis.tscn`, `scenes/MainMenu.tscn` button, `scripts/main_menu.gd` wire, `scripts/achievements_panel.gd` roster, `scripts/game_state.gd` (SPEEDRUN_TARGETS 200 s + ARENA_MODS ultimate), `tests/test_citadel_loads.gd`.

### LOG-0197 [loop50/enemy] PerfectMirrorZombie — heavy/full-charge only

- **Action:** new `scripts/perfect_mirror_zombie.gd` extends MirrorZombie. Override `take_damage`: `knockback_strength < 8.0` (anything except heavy or full-charged release) reflects FULL damage at the player (vs MirrorZombie's 30%) + cyan spark + parry SFX. `>= 8.0` calls `super.take_damage` which walks PerfectMirror → MirrorZombie (passes through since kb_str > 0) → Zombie.take_damage for the actual HP/knockback handling.
- Distinct silver-blue palette (`(1.20, 1.25, 1.40)` lit, `(1.10, 1.30, 1.50)` rim @ 1.85, outline thickness 0.038, cool-blue outline color) so the player can pick them out of mixed-mirror crowds at a glance.
- Initial parse error: tried `Zombie.take_damage(self, ...)` to skip the parent's reflection, which isn't valid GDScript. Fixed by using `super.take_damage(...)` — works because MirrorZombie's super-call branch already passes through to Zombie when kb_str > 0.
- **Why:** MirrorZombie was eventually beaten with patient heavy spam; PerfectMirror requires INPUT precision (full charge release at the right moment) — the highest combat skill ceiling enemy yet, suitable for the Apotheosis capstone.
- **Files:** new `scripts/perfect_mirror_zombie.gd`, new `scenes/PerfectMirrorZombie.tscn`.

### LOG-0196 [loop50/system] Daily-streak rune multiplier

- **Action:** new `daily_streak_rune_mult()` helper in GameState — returns `1.0 + min(daily_streak, 30) * 0.01`, capped at +30% bonus runes for a 30+ day streak. Applied in `Zombie.gd` DEAD branch alongside `difficulty_rune_mult * arena_rune_mult`. Active on EVERY arena, not just the daily.
- **Why:** the daily streak (iter 40) only had a per-day completion toast — no permanent reward for keeping the chain alive. The rune mult turns a long streak into a tangible incentive that compounds with all other rune sources, so a 14-day-streak player on a Cruel run effectively earns more than a fresh save on the same content.
- **Files:** `scripts/game_state.gd` (DAILY_STREAK_MULT_PER_DAY const + DAILY_STREAK_MULT_CAP const + daily_streak_rune_mult helper), `scripts/zombie.gd` (apply in rune_award math).

## 2026-05-10 — loop iter 49 — dodge dir vfx, tessera

### LOG-0195 [loop49/scene] Tessera.tscn — 3×3 hazard tile grid (49th map)

- **Action:** 28×28 dark-blue arena with TWO raised gold safe lanes (2×0.4×28) at x=±10 — these never have hazards, give the player a guaranteed traverse path. Center **3×3 hazard tile grid** at z=−8/0/+8, x=−4/0/+4 with phases staggered diagonally (0/1/2 across rows, 1.5/0.5/2.5 middle, 2/0/1 bottom) so adjacent tiles never fire simultaneously — there's always a safe diagonal path through the grid. 2 Yaku spawn at the safe lane endpoints, 2 stationary Skeleton snipers across the long diagonals to apply pressure while the player picks the rhythm. Tier `veteran` (1.05×/1.05×/1.20×). Speedrun target 85 s.
- **Why:** existing hazard-tile maps (Forge, Cinder, Glasshouse) had hazards in lines or rings. A grid forces the player to read PHASE patterns across BOTH axes simultaneously — same data, different mental model. Safe lanes prevent the map from being a pure platform-puzzle by giving fight space, while snipers force the player to break LOS by stepping INTO the grid.
- **Files:** new `scenes/Tessera.tscn`, `scenes/MainMenu.tscn` button, `scripts/main_menu.gd` wire, `scripts/achievements_panel.gd` roster, `scripts/game_state.gd` (SPEEDRUN_TARGETS 85 s + ARENA_MODS veteran), `tests/test_citadel_loads.gd`.

### LOG-0194 [loop49/feel] Dodge-direction VFX

- **Action:** new `_dodge_trail_color()` helper in player_controller. Takes the dodge direction, projects it through the camera-rig basis to find the dominant cardinal axis in CAMERA-LOCAL space, then returns:
  - **Forward** (negative local-z) → cyan `(0.55, 0.95, 1.0)` — same as the original trail color, preserved as default
  - **Back** (positive local-z) → magenta `(1.30, 0.50, 1.30)`
  - **Right** (positive local-x) → amber `(1.30, 0.92, 0.42)`
  - **Left** (negative local-x) → teal `(0.45, 1.10, 0.85)`
- `_tick_dodge` calls this on every trail-spark spawn (every 0.085 s during the 0.35 s dodge), so a single dodge produces 4 sparks all the same color.
- Falls back to the original cyan if `camera_rig` is null or the dodge direction has no horizontal component (defensive — shouldn't happen).
- **Why:** dodge trails were ALL cyan regardless of which way the player rolled, making replays / spectator footage hard to read. Per-direction colors let viewers (or the player's own muscle memory) instantly map dodge direction to a visual cue. Forward-cyan stays the same to avoid breaking existing player intuition for the most common dodge.
- **Files:** `scripts/player_controller.gd` (`_dodge_trail_color` helper + `_tick_dodge` color call).

## 2026-05-10 — loop iter 48 + user fix — outline boost, lifetime milestones

### LOG-0193 [user/fix] Cel outline presets felt too subtle

- **Repro:** user reported "ฉันปรับให้ border น้อยลงแต่ยังเห็นเยอะอยู่เลย" — set the outline preset to thinner (Thin), but the in-game character still has a clearly visible border. The change was happening, just imperceptibly — Thin's mult was 0.55 (only ~half) and the default base was 0.025 m, so even Thin produced a ~0.014 m outline that's still visually thick.
- **Action:**
  1. **More dramatic mults**: `CEL_OUTLINE_MULTS` now `{off: 0.0, thin: 0.25, standard: 1.0, bold: 2.20}`. Thin is now ~quarter (0.0045 m at the new default base), Bold is ~double (0.040 m), Off is fully zero.
  2. **Smaller default base**: 0.025 → 0.018, closer to the shader's `outline_default.tres` baseline of 0.012 — palettes that don't specify their own outline_thickness now render thinner from the start.
  3. **Whole-tree sweep on preset change**: setters now pass `get_tree().root` (instead of `get_tree().current_scene`) into `update_global_settings`, so even autoload-attached or pause-menu meshes pick up the change. `update_global_settings` also falls back to root if `null` is passed.
- **Why:** the perceptual gap between Thin and Bold was too small. Quartering Thin and doubling Bold gives an obvious "off / barely visible / normal / chunky" 4-step ladder that matches user expectations from anime-rendering settings in other games.
- **Files:** `scripts/game_state.gd` (CEL_OUTLINE_MULTS retune + setters use root), `scripts/cel_shade_applier.gd` (default base 0.018 + null-root fallback in update_global_settings).

### LOG-0192 [loop48/system] Lifetime milestone toasts

- **Action:** new `lifetime_milestones: Dictionary` (string ID → bool) in GameState, persisted under `lifetime/milestones`. New `_check_milestone(prefix, value, thresholds)` helper iterates a threshold list — for every threshold the player has crossed AND not yet recorded, sets the flag, fires gold "MILESTONE · <PREFIX> <value>" toast, saves. New `_fmt_thousands` GameState helper for comma formatting in the toast text.
- Three milestone tracks:
  - **Kills**: `[100, 500, 1000, 5000]` — checked in `record_kill`
  - **Boss kills**: `[10, 50, 100]` — also checked in `record_kill` when `is_boss`
  - **Runes**: `[1000, 5000, 10000, 50000, 100000]` — checked in `add_runes`
- Each fires exactly once per save (idempotent against re-loads), wiped by reset_progress.
- **Why:** lifetime stats were silent — players had no moment of "I just hit a thousand kills". Threshold toasts give the long arc of the game discrete celebratory beats without inflating any numbers or affecting balance.
- **Files:** `scripts/game_state.gd` (lifetime_milestones field + _check_milestone helper + KILL/BOSS/RUNE_MILESTONES const arrays + record_kill/add_runes hooks + save/load + reset wipe + _fmt_thousands).

## 2026-05-10 — loop iter 47 — lifetime stats, bastion outfit, loom

### LOG-0191 [loop47/scene] Loom.tscn — splitter + lobber + storm in tight 25m disc (48th map)

- **Action:** 25 m circular dark-blue disc (radius 12.5 — smaller than most arenas) with concentric outer ring + 4 inner pillars (1×5×1, blue emission tint at 0.30) at the corners ±4 forming a square. StormZone (radius 11, interval 4.2 s, damage 18, telegraph 1.05 s) covers most of the floor. Spawns 3 SplitterZombies (HP 80, DMG 16, speed 2.4) on the perimeter and 1 Lobber (HP 75, DMG 14) on the south edge. Branch + portal at opposite NW/SE corners. Tier `expert` (1.15×/1.10×/1.35×). Speedrun target 105 s.
- **Why:** the threat-stack maps so far (Echo, Crucible, Vortex, Crown) all sat in 30+ m arenas. Loom shrinks the floor and adds storm strikes so the four pillars become CRITICAL cover/kiting points — splitter spawnlings + lobber AOEs + bolts force the player to weave between cover points constantly rather than camping any one spot.
- **Files:** new `scenes/Loom.tscn`, `scenes/MainMenu.tscn` button, `scripts/main_menu.gd` wire, `scripts/achievements_panel.gd` roster, `scripts/game_state.gd` (SPEEDRUN_TARGETS 105 s + ARENA_MODS expert), `tests/test_citadel_loads.gd`.

### LOG-0190 [loop47/system] Bastion outfit — gated by Apex all-class clear

- **Action:** added 6th OUTFIT entry `bastion` with the warmest, most aggressive palette: warm-amber tint, brown shadow, ochre mid, peach lit, vibrant gold rim at strength 2.10 (highest of any outfit — silhouette glows like sunlit metal). Unlock check: `is_all_classes_cleared("res://scenes/Apex.tscn")` — full mastery of the hardest map. Lock hint: "clear Apex with all 3 classes". MainMenu Outfits row now has 6 buttons.
- Outfit progression ladder is now: **default → crimson** (3 boss arenas) → **frost** (Threshold) → **eclipse** (Crown all-class) → **aurora** (Apex single-clear) → **bastion** (Apex all-class). Six rungs, three difficulty branches each requiring a different mastery axis (breadth, peak depth, peak breadth).
- **Why:** Apex needed a "you actually mastered every angle of it" reward distinct from the single-clear Aurora. Bastion is the prestige cap — visible to anyone watching a clip that this player is at the top.
- **Files:** `scripts/game_state.gd` (Bastion OUTFITS entry + is_outfit_unlocked / outfit_lock_hint branches), `scenes/MainMenu.tscn` (Bastion button), `scripts/main_menu.gd` (6th outfit added).

### LOG-0189 [loop47/system] Lifetime cumulative stats

- **Action:** new GameState fields persisted under `lifetime/*` section in save.cfg: `lifetime_runes` (sum of every rune ever paid), `lifetime_kills` (any zombie ever killed), `lifetime_boss_kills` (subset for boss-group only), `lifetime_deaths` (player deaths). Helpers `record_kill(is_boss)` and `record_death()`.
- `Zombie.gd` DEAD branch now calls `gs.record_kill(is_boss)` after the existing rune-payout block. `Player.take_damage` calls `gs.record_death()` when `hp <= 0`. `add_runes` increments lifetime_runes alongside the live `runes` counter.
- `record_kill` saves to disk every 25 kills (avoid disk thrash mid-fight); `record_death` always saves immediately (rare event, important to preserve).
- AchievementsPanel now has a gold header line at the very top: `lifetime:   12,345 runes  ·  245 kills  ·  18 boss kills  ·  8 deaths` (with a custom `_fmt_thousands` helper for comma formatting).
- **Why:** the player had no aggregate sense of "how much has this save lived through". Per-arena stats and live counters are great mid-run, but a lifetime header is a satisfying flex/progress marker that survives any number of arena resets and gives meaning to splitter-heavy maps where kill counts spike.
- **Files:** `scripts/game_state.gd` (lifetime_* fields + record_kill / record_death + add_runes increment + save/load + reset wipe), `scripts/zombie.gd` (record_kill on death), `scripts/player_controller.gd` (record_death on take_damage), `scripts/achievements_panel.gd` (header line + `_fmt_thousands` helper).

## 2026-05-10 — user request — cel-shade preview viewport in Settings

### LOG-0188 [user/feel] Live cel-shade preview inside Settings menu

- **Repro:** user opened Settings from MainMenu, toggled Cel outline / lighting presets, and saw nothing change — because the MainMenu has no 3D meshes to apply to. Even from in-game pause, the dimmer (alpha 0.55) makes the actual scene's character only faintly visible behind the menu panel.
- **Action:** added a 3D preview viewport directly inside `SettingsMenu.tscn`:
  - new `PreviewRow` HBoxContainer with a label + SubViewportContainer
  - SubViewport (360×160) with its own WorldEnvironment, DirectionalLight3D, Camera3D angled at the preview meshes
  - PreviewSphere (radius 0.55, pale crimson palette) + PreviewFloor (3×0.10×3, cool grey palette) — sphere reads outline + lit/mid/shadow ramp clearly; floor reads outline + shadow tone
  - `render_target_update_mode = 4` (always) so the viewport repaints continuously even while paused
- `settings_menu.gd::_ready` now calls `CelShadeApplier.apply` on both preview meshes with explicit palette dictionaries (so shadow/lit/outline are present from the start, not relying on shader defaults).
- `_set_outline` / `_set_lighting` setters now also call `CelShadeApplier.update_global_settings(preview_viewport)` after the global setter — defensive double-tick to guarantee the preview reflects the new state even if the current_scene-walker missed something inside the SubViewport's separate render world.
- **Why:** the user's "settings don't apply" report was correct *from the MainMenu* — there was nothing to apply to. The preview turns the menu into a self-contained workshop where every toggle gives instant visual feedback regardless of where the menu was opened from. Continues to apply to the live game scene as before.
- **Files:** `scenes/SettingsMenu.tscn` (PreviewRow + SubViewport + sphere/floor + sky/env subresources), `scripts/settings_menu.gd` (preview node refs, cel_shade.apply on _ready, double-tick on preset change).

## 2026-05-10 — loop iter 46 — aurora outfit, timer modifier, antechamber

### LOG-0187 [loop46/scene] Antechamber.tscn — recovery hub (47th map)

- **Action:** 28×28 cool-grey arena with raised central gold dais (8×8 m, y=0.5) and two side-step ramps (E/W, rotated 90°) for elevation. Drops 1 RelicShrine (north of dais) + 1 ShrineRefresher (south of dais) inside the dais ring. 4 Yaku at the corners (HP 60, DMG 12, speed 2.6 — Sanctuary-tier easy). Single HealOrb at the west side near the Branch. Pale fog + warm amber central light. Tier `novice` (0.95×/0.95×/1.00× — even softer than Sanctuary so it's a true mid-run breather). Speedrun target 50 s.
- **Why:** Sanctuary was the only no-pressure recovery map and its 3 shrines + refresher were all on the floor. Antechamber elevates the shrine + refresher onto a central dais so the player physically climbs up to interact, mirroring the "this is a sanctified space" feeling. Smaller footprint than Sanctuary keeps the visit short — useful between Crucible/Apex grinds.
- **Files:** new `scenes/Antechamber.tscn`, `scenes/MainMenu.tscn` button, `scripts/main_menu.gd` wire, `scripts/achievements_panel.gd` roster, `scripts/game_state.gd` (SPEEDRUN_TARGETS 50 s + ARENA_MODS novice), `tests/test_citadel_loads.gd`.

### LOG-0186 [loop46/system] TIMER daily modifier

- **Action:** added 6th DAILY_MODIFIERS entry `timer` — pure flag (all stat mults 1.0), but `mark_daily_completed(took_damage, clear_seconds)` now takes a clear-time arg too. When TIMER is active AND `clear_seconds <= SPEEDRUN_TARGETS[arena]`, awards `DAILY_TIMER_BONUS = 75` runes via gold "DAILY · TIMER MET · +75 runes" toast. Stacks with NO HIT (50) + arena's own SPEEDRUN_REWARD (50) — a flawless speed-clear of a TIMER daily can pay 175+ runes on top of regular kill payout. HUD passes `_run_seconds` (already tracked for the run timer) into the call.
- **Why:** speedrunning the daily was an implicit goal but had no reward beyond bragging rights. TIMER days turn it into a paid challenge and reward players who've internalized arena layouts. Picking the SPEEDRUN_TARGETS table (already set per-arena in iter 23+) means difficulty is auto-tuned without new data.
- **Files:** `scripts/game_state.gd` (DAILY_MODIFIERS entry + DAILY_TIMER_BONUS + mark_daily_completed signature + bonus branch), `scripts/hud.gd` (pass _run_seconds).

### LOG-0185 [loop46/system] Aurora outfit — gated by Apex clear

- **Action:** added 5th OUTFIT entry `aurora` with prismatic palette: pale white tint, deep teal shadow, mint mid, warm-white lit, vibrant cyan rim at strength 1.85 (the most aggressive rim of any outfit, makes the silhouette glow like an aurora veil). Unlock check returns true when `is_arena_cleared("res://scenes/Apex.tscn")` — single-arena gate, distinct from Eclipse's all-class Crown gate. Lock hint reads "clear Apex". MainMenu Outfits row now has 5 buttons.
- **Why:** Eclipse rewards 3× Crown grind; Aurora rewards a single peak Apex clear. Two different mastery vectors — width vs depth — both unlocking distinct cosmetics rather than gating the same one.
- **Files:** `scripts/game_state.gd` (Aurora OUTFITS entry + is_outfit_unlocked / outfit_lock_hint branches), `scenes/MainMenu.tscn` (Aurora button), `scripts/main_menu.gd` (5th outfit added to refresh loop).

## 2026-05-10 — user request — cel-shade settings menu

### LOG-0184 [user/system] Cel-shade outline + lighting presets in Settings

- **Action:** new persisted GameState fields:
  - `cel_outline_preset: String` — `"off" / "thin" / "standard" / "bold"` mapping to multipliers `0.0 / 0.55 / 1.0 / 1.65` (so `off` actually disables outlines, `bold` makes them visibly chunky)
  - `cel_lighting_preset: String` — `"soft" / "standard" / "hard"` mapping to (shadow_mult, lit_mult) pairs (1.20/0.92 / 1.00/1.00 / 0.72/1.18). Soft = compressed shadow-to-lit range (less stylized); hard = exaggerated (more anime).
- New helpers `cel_outline_mult / cel_shadow_mult / cel_lit_mult` consumed by:
  - `CelShadeApplier._shade_one` — applies the outline mult AT material-creation time (per-actor base × global mult, clamped to 0..0.10)
  - `CelShadeApplier._apply_lighting` — multiplies the per-actor shadow/lit colors by the global mults at apply time
  - `CelShadeApplier.update_global_settings(root)` — NEW retroactive sweep that walks the live mesh tree and rewrites outline_thickness + shadow_color + lit_color on every cel-shaded MeshInstance3D using the CURRENT preset values. Caches the original palette values via `set_meta("_base_outline" / "_base_shadow_<i>" / "_base_lit_<i>")` so successive calls re-scale the original, not the already-modified, values.
- `set_cel_outline_preset(id)` and `set_cel_lighting_preset(id)` setters save + call `update_global_settings(get_tree().current_scene)` so the change is visible immediately, plus toast.
- New SettingsMenu rows:
  - **Cel outline** — 4 buttons (Off / Thin / Standard / Bold), tinted gold when selected
  - **Cel lighting** — 3 buttons (Soft / Standard / Hard), tinted gold when selected
- Both rows refresh on `open()` and on each click via `_refresh_cel_buttons()`.
- **Bug fix:** initial implementation used `var gs := <ternary>` which Godot 4 couldn't infer. Replaced with explicit `var gs = null; if Engine.get_main_loop() != null: gs = ...` — parser now accepts.
- **Why:** every player wanted to dial in the cel look — the previous baked-in outline thickness (0.025 default) and fixed shadow ramp were a take-it-or-leave-it choice. Outline `off` is useful for screenshot/photo mode; `bold` is a deliberate anime look. Hard lighting gives a shōnen punchier silhouette; soft is closer to a neutral PBR feel for players who find cel-shading too aggressive.
- **Files:** `scripts/game_state.gd` (cel preset fields + helpers + setters + save/load), `scripts/cel_shade_applier.gd` (outline + lighting reads gs + new `update_global_settings` retroactive sweep), `scenes/SettingsMenu.tscn` (OutlineRow + LightingRow), `scripts/settings_menu.gd` (button wires + `_set_outline / _set_lighting / _refresh_cel_buttons`).

## 2026-05-10 — loop iter 45 — eclipse outfit, slip hud, apex

### LOG-0183 [loop45/scene] Apex.tscn — sole-boss with full hazard stack (46th map)

- **Action:** TIGHT 28 m disc (radius 14, smaller than Threshold's 36 m) with concentric gold rings. Spawns ONE Pumpkinhulk boss with the heaviest stats yet: HP 800, DMG 50, speed 2.1, outline thickness 0.040 (visibly thicker than every prior boss). Layered hazards: StormZone (radius 12, interval 5.5 s, damage 25, telegraph 0.95 s — faster than other storm maps) + AntigravZone (on 1.8 s / off 5.5 s — shortest active phase in any map, forces commit to ceiling kit fast). Black sky with magma-red horizon; heavy fog (density 0.038) so the player can't see the boss from across the disc. Tier `ultimate` (1.30×/1.25×/1.65× — highest mults in the game). Speedrun target 150 s.
- **Why:** wanted a single-boss map that DOESN'T just scale up Threshold's stats — Apex layers storm + antigrav over a tighter floor so the player can't kite forever. The 1.8 s antigrav window means the player's slam-jump REPRISE rhythm becomes core to staying ahead of the storm strikes. Apex is the "every system at once" capstone for players who've cleared Threshold and want a harder permanent encounter.
- **Files:** new `scenes/Apex.tscn`, `scenes/MainMenu.tscn` button, `scripts/main_menu.gd` wire, `scripts/achievements_panel.gd` roster, `scripts/game_state.gd` (SPEEDRUN_TARGETS 150 s + ARENA_MODS ultimate), `tests/test_citadel_loads.gd`.

### LOG-0182 [loop45/feel] HUD slip indicator

- **Action:** new `SlipLabel` ("ICE  ❄") on HUD, anchored center-screen below the REPRISE label. `_process_slip` reads `player.slip_intensity` each frame — when > 0, sets modulate alpha to `0.40 + intensity * 0.55` so weak frost (Marsh's 0.6) reads as soft tint and a Glacier full-ice patch (0.82) reads as bright. Lerps to 0 cleanly when the player exits the slip zone.
- **Why:** slip was an invisible mechanic — players felt the inertia but couldn't tell when it kicked in or how strong it was. The intensity-scaled alpha turns the indicator into a barometer for slip strength, useful especially in Caldera where 4 different slip patches share the same arena.
- **Files:** `scenes/HUD.tscn` (SlipLabel node), `scripts/hud.gd` (_process_slip + call from _process).

### LOG-0181 [loop45/system] Eclipse outfit — gated by Crown all-class clear

- **Action:** added 4th OUTFIT entry `eclipse` with deep-violet/black palette and warm gold rim — the "void crowned" colorway. Unlock check in `is_outfit_unlocked`: returns true only when `is_all_classes_cleared("res://scenes/Crown.tscn")` is true (Crown cleared with drifter + vanguard + nimble). Lock hint reads "clear Crown with all 3 classes". MainMenu Outfits row now has 4 buttons; the iteration-driven `_refresh_outfits` automatically picks up the new entry without changing the lock-suffix logic.
- **Why:** the previous outfit ladder topped at "clear Threshold" — there was no cosmetic reward for the per-class grind shipped in iter 41/42. Eclipse extends the ladder one more rung: it's the 3× Crown clear medal externalized as a wearable.
- **Files:** `scripts/game_state.gd` (Eclipse OUTFITS entry + is_outfit_unlocked / outfit_lock_hint branches), `scenes/MainMenu.tscn` (Eclipse button), `scripts/main_menu.gd` (4th outfit wired through the existing per-button refresh loop).

## 2026-05-10 — loop iter 44 — outfit gates, reprise counter, last refrain

### LOG-0180 [loop44/scene] LastRefrain.tscn — boss-rush + brood (45th map)

- **Action:** 44 m circular dark-amber arena (radius 22, matches Crown's size) with concentric gold rings (mid r=11.4, outer r=22.0), 4 cardinal gold pillars (1.4×7×1.4) further out at ±16. Spawns 2 mini-bosses + 3 splitters at the far end so the player engages bosses near center while splitters apply south-side pressure: FireTrailBoss (E, HP 200, DMG 22, speed 2.4) + FrostTrailBoss (W, HP 220, DMG 22, speed 2.0) + 3 SplitterZombies (south side at ±8 and 0, HP 90 → spawn 6 small after split). Branch dead-center for a tactical mid-fight rest. Tier `ultimate` (1.20×/1.15×/1.55×). Speedrun target 170 s.
- **Why:** Crown was 3 simultaneous bosses with no mob support; Last Refrain trades one boss for SPLITTER pressure so the player has to manage waveable trash (post-split ~6 small enemies) WHILE staying clear of fire+frost trails. Wider arena than Vortex with a usable central rest point gives a strategic-retreat option absent from the existing trail-boss maps.
- **Files:** new `scenes/LastRefrain.tscn`, `scenes/MainMenu.tscn` button, `scripts/main_menu.gd` wire, `scripts/achievements_panel.gd` roster, `scripts/game_state.gd` (SPEEDRUN_TARGETS 170 s + ARENA_MODS ultimate), `tests/test_citadel_loads.gd`.

### LOG-0179 [loop44/feel] Slam-jump REPRISE numeric counter

- **Action:** HUD `_process_reprise` now reads BOTH `player._free_jump_charges` AND `player._free_jump_time` and renders `REPRISE  ↑ × N  ·  M.Ms` instead of the static "REPRISE  ↑". Player can now read the exact remaining window (0.7 → 0.0 s) so timing the next jump becomes precise rather than a guess.
- **Why:** the old indicator told the player they had a charge but not how long they had to use it. Mid-air commits feel different at 0.6s vs 0.1s remaining; numeric readout removes the ambiguity.
- **Files:** `scripts/hud.gd`.

### LOG-0178 [loop44/system] Outfit unlock gating

- **Action:** new `is_outfit_unlocked(id)` and `outfit_lock_hint(id)` helpers in GameState:
  - **default** — always unlocked
  - **crimson** — clear at least 3 of (Sanctum/Cathedral/Garden/Abyss) boss arenas
  - **frost** — clear Threshold (the final boss)
- `set_outfit(id)` now checks unlock state and refuses with a magenta "OUTFIT LOCKED · <hint>" toast if denied. MainMenu `_refresh_outfits` rewrites the locked button's text to `Crimson  (locked · clear 3 boss arenas)` and tints it dark grey.
- **Why:** outfits had been free since iter 28 — no progression. Gating Crimson behind early-game boss progress and Frost behind the literal final boss creates a cosmetic reward arc that mirrors the difficulty curve the player just climbed.
- **Files:** `scripts/game_state.gd` (is_outfit_unlocked / outfit_lock_hint helpers + set_outfit gate), `scripts/main_menu.gd` (`_refresh_outfits` lock-aware label rewrite).

## 2026-05-10 — loop iter 43 — best-streak prs, milestones, vault of faces

### LOG-0177b [loop43/bug] `vault_btn` collided with existing iter-12 var

- **Repro:** booting MainMenu after iter 43 wired the new VaultOfFaces button: `Parse Error: Variable "vault_btn" has the same name as a previously declared variable. main_menu.gd:45`. Fail happened because Vault.tscn (iter 12 — the 1v1 duel arena) already had a `@onready var vault_btn` at line 22, and the new VaultOfFaces wire reused the same identifier.
- **Fix:** renamed the VaultOfFaces var to `vof_btn` everywhere (declaration, signal connect, per-scene dict). Old `vault_btn` (Vault.tscn) keeps its name.
- **Files:** `scripts/main_menu.gd` (3 sites).

### LOG-0177 [loop43/scene] VaultOfFaces.tscn — mirror corridor (44th map)

- **Action:** narrow 10×36 hall along z-axis with SIX tall metallic-blue mirror panels (0.4×6×5, metallic 0.92, roughness 0.12, blue emission) lining both walls at z=−10/0/+10. Spawns 6 MirrorZombies (HP 110, DMG 16, speed 2.6) staggered along the corridor centerline + 2 deeper at the ends. Center RelicShrine (single roll → bait Wrath play to actually damage the mirrors). 2 HealPatches at the far ends. Pale-blue sky + cool fog. Tier `expert` (1.20×/1.10×/1.40×). Speedrun target 130 s.
- **Why:** Mirage tested mirror combat in an open arena; Vault of Faces tests it in a TIGHT space where the player can't easily kite. Six mirrors + narrow walls force constant heavy/charged commits — the corridor topology means a single mishit drains stamina + reflects damage from multiple enemies at once. The bait shrine adds risk-reward decision before engaging.
- **Files:** new `scenes/VaultOfFaces.tscn`, `scenes/MainMenu.tscn` button, `scripts/main_menu.gd` wire, `scripts/achievements_panel.gd` roster, `scripts/game_state.gd` (SPEEDRUN_TARGETS 130 s + ARENA_MODS expert), `tests/test_citadel_loads.gd`.

### LOG-0176 [loop43/system] MainMenu streak medals row

- **Action:** new `StreakMedals` Label centered above the daily button on MainMenu, showing `BOSS STREAK PR · xN  ·  DAILY STREAK · M days` in gold. Hidden when both PRs are 0 so a fresh save doesn't show empty medal text. Connects to `best_boss_streak_changed` signal so the row updates live if a new PR fires while sitting on the menu (cron-tick scenario). New `_refresh_streak_medals()` method + call site in `_ready`.
- **Why:** PRs were buried in achievements panel — players had no quick read on their progression highs. Surfacing them prominently at MainMenu gives the run loop a constant "you've done X, now beat it" prompt, similar to the speedrun split shown in run timer.
- **Files:** `scenes/MainMenu.tscn` (StreakMedals Label), `scripts/main_menu.gd` (`_refresh_streak_medals` + signal hookup).

### LOG-0175 [loop43/system] Best boss streak persistence + daily milestones

- **Action:** new `best_boss_streak: int` GameState field tracking lifetime PR (separate from per-run `boss_streak`). `register_boss_kill` now compares + bumps + saves on improvement, fires "NEW BOSS STREAK PR · xN" toast at PR ≥ 3 (avoids spam on early kills). New `best_boss_streak_changed` signal. Persisted to `progress/best_boss_streak`, wiped by reset_progress.
- Also added daily-streak milestone toasts at exactly 7 / 30 / 100 days — fires the louder gold "DAILY STREAK MILESTONE · N days" notify on top of the regular streak toast, so reaching a milestone day feels distinct from another consecutive-day clear.
- **Why:** the existing `boss_streak` reset on death meant a 7-streak run produced no lasting record. Now the high-water mark survives any number of failed runs. Milestones add discrete "level-up" moments to the daily-challenge cadence so it doesn't just feel like an endless ratchet.
- **Files:** `scripts/game_state.gd` (best_boss_streak field + signal + register_boss_kill PR check + milestone branch in mark_daily_completed + save/load + reset wipe).

## 2026-05-10 — loop iter 42 — all-class medal, daily no-hit, procession

### LOG-0174 [loop42/scene] Procession.tscn — corridor walkway gauntlet (43rd map)

- **Action:** narrow 12×40 corridor along z-axis. Two raised 3×0.4×40 gold walkways at ±7.5 (top y=2.6) line the long edges, each backed by a 0.6×4×40 wall spine that prevents the player from jumping over. East walkway has 2 LOBBERs at z=±8 raining AOE down on the floor; West walkway has 2 stationary RangedZombie snipers at z=±8 with line-of-sight projectiles. 3 fast Yaku stalkers (HP 60, speed 3.0) patrol the corridor. Magenta-rose lighting + dark floor for contrast. Branch + portal at the long ends; HealOrbs at ±16. Tier `veteran` (1.05×/1.05×/1.20×). Speedrun target 70 s.
- **Why:** wanted a long-axis pressure map distinct from the disc/box arena pattern. Player has to cover ground while elevation forces them to alternate between dodging (lobs) and breaking line of sight (snipers) every step. The walkways are too tall to easily slam-attack (would need a careful jump+slam combo), so the threats are largely "manage from below".
- **Files:** new `scenes/Procession.tscn`, `scenes/MainMenu.tscn` button, `scripts/main_menu.gd` wire, `scripts/achievements_panel.gd` roster, `scripts/game_state.gd` (SPEEDRUN_TARGETS 70 s + ARENA_MODS veteran), `tests/test_citadel_loads.gd`.

### LOG-0173 [loop42/system] Daily challenge — no-hit bonus

- **Action:** new `DAILY_NOHIT_BONUS = 50` const + `mark_daily_completed(took_damage: bool = false)` signature change. When daily is completed AND `took_damage == false`, awards +50 runes via `add_runes` + green "DAILY · NO HIT · +50 runes" toast. HUD's clear-recording branch now passes `_took_damage_this_run` (existing field) into the call so the bonus only triggers on flawless daily clears.
- **Why:** dailies were a one-and-done — once you cleared, no incentive to retry for skill. The no-hit bonus adds a 50-rune meta-goal that rewards practiced players without altering normal arena flawless rewards. Stacks with daily streak so a perfect run on day 5 gives streak toast + bonus runes.
- **Files:** `scripts/game_state.gd` (DAILY_NOHIT_BONUS const + took_damage param + bonus award branch), `scripts/hud.gd` (pass _took_damage_this_run on clear).

### LOG-0172 [loop42/system] All-class clear medal

- **Action:** new `is_all_classes_cleared(scene_path) -> bool` helper in GameState — returns true when every key of `CLASSES` (drifter/vanguard/nimble) appears in `classes_cleared_for(scene_path)`. AchievementsPanel's per-class clear row now appends `🏵 ALL-CLASS` in gold tint when all 3 are done; otherwise stays the original blue. Cleanly extends iter 41's class_clears tracking with a recognizable mastery medal per arena.
- **Why:** per-class tracking (iter 41) was just dots — no visual reward for actually completing a 3× run. The medal turns the "go back and clear with vanguard" task into a satisfying objective with a clear payoff line in the achievements panel.
- **Files:** `scripts/game_state.gd` (is_all_classes_cleared helper), `scripts/achievements_panel.gd` (gold suffix).

## 2026-05-10 — loop iter 41 — class clears, shrine refresh, caldera

### LOG-0171 [loop41/scene] Caldera.tscn — hot core + ice ring contrast (42nd map)

- **Action:** 36 m circular dark disc (radius 18), striking thermal-zone composition: glowing **lava core** at center (4.5 m radius cylinder, emissive orange `(1.45, 0.42, 0.18)`, energy 1.6) backed by a static FloodZone (low=high=0.35, period 99, damage 5/0.6 s) so any player inside the core takes chip burn. Surrounding **ice ring** torus (inner r=9.5, outer r=11.5, blue emission) with 4 Cylindrical SlipPatch zones (radius 1.8, intensity 0.55) at the cardinals on the ice band — slip on entry/exit. 2 Warzombie at NE/SW corners + 2 fast Skeletonzombie at NW/SE corners (HP 60, speed 3.2). Hot/orange sky + heavy ember fog. Tier `expert` (1.15×/1.10×/1.30×). Speedrun target 95 s.
- **Why:** wanted a single map where the player has to PHYSICALLY move between two opposing terrain types every fight — center fights are short bursts (lava chip), perimeter fights are slip-prone (ice). The 4-quadrant slip layout means a kited fight will loop the player through every patch type.
- **Files:** new `scenes/Caldera.tscn`, `scenes/MainMenu.tscn` button, `scripts/main_menu.gd` wire, `scripts/achievements_panel.gd` roster, `scripts/game_state.gd` (SPEEDRUN_TARGETS 95 s + ARENA_MODS expert), `tests/test_citadel_loads.gd`.

### LOG-0170 [loop41/system] Sanctuary "refresh shrines" trade interactable

- **Action:** new `scripts/shrine_refresher.gd` StaticBody3D + interact Area3D mirroring RelicShrine layout. Press E inside the area: calls `gs.refresh_shrines(scene_path)` which costs 50 runes (new `SHRINE_REFRESH_COST` const), erases the scene's `consumed_shrines` entry, emits runes_changed + saves. Then walks `get_nodes_in_group("relic_shrine")` and re-revives any shrine whose path is no longer in the consumed list — clears their `_spent` flag, restores GlowMesh modulate, restores StoneLight energy. Toast "SHRINES REFRESHED · -50 runes" on success; "REFRESH · need 50 runes" if broke. New `scenes/ShrineRefresher.tscn` (green emission cube to distinguish from violet shrines). Dropped one in Sanctuary at `(0, 0, 10)`.
- **Why:** shrine persistence (iter 38) made Sanctuary's 3 shrines effectively a one-shot tour. The trade option restores the choice loop without making it free — runes are the player's main currency, so spending 50 of them for re-rolls forces them to weigh "am I willing to delay an upgrade for another shrine spin?".
- **Files:** new `scripts/shrine_refresher.gd`, new `scenes/ShrineRefresher.tscn`, `scenes/Sanctuary.tscn` (1 instance), `scripts/game_state.gd` (`SHRINE_REFRESH_COST` const + `refresh_shrines(scene_path)` helper).

### LOG-0169 [loop41/system] Per-class clear tracking

- **Action:** new `class_clears: Dictionary<scene_path, Array<class_id>>` field in GameState + `mark_class_cleared(path, id)` and `classes_cleared_for(path)` helpers. `record_clear_time` now calls `mark_class_cleared(path, class_id)` on every clear. AchievementsPanel renders a 4th line per cleared arena: `classes:  drifter ✓   vanguard ·   nimble ✓` — each badge `✓` if the class is in the array, `·` otherwise. Persisted to save.cfg, wiped by reset_progress.
- **Why:** classes (iter 28) were a one-time pick — the player had no incentive to replay maps with different classes since there was no record. Per-class tracking creates a 3× completion goal across the 41 main maps without changing any combat balance, and surfaces the data for a future "all-class clear" achievement.
- **Files:** `scripts/game_state.gd` (class_clears field + helpers + save/load + reset wipe + record_clear_time hook), `scripts/achievements_panel.gd` (per-class badge row).

## 2026-05-10 — loop iter 40 — daily streak, more modifiers, crown

### LOG-0168 [loop40/scene] Crown.tscn — 3 simultaneous mini-bosses (41st map)

- **Action:** 44 m circular dark disc (radius 22, biggest in the game) with concentric gold rings (inner r=6.4, outer r=22.0), magenta-rose atmosphere (sky horizon `(0.62, 0.32, 0.55)`, central light `(1.40, 0.55, 1.20)` energy 1.8). Spawns THREE bosses simultaneously at 120°-spaced positions: FireTrailBoss (E, HP 220 Warzombie + fire trail), FrostTrailBoss (W, HP 240 Pumpkinhulk + frost slip trail), and a STANDARD Boss (S, HP 320 Pumpkinhulk with the full slam/sweep/charge attack rotation). Branch at south edge so the player has to retreat through fire/frost trail damage to rest. Tier `ultimate` (1.25×/1.20×/1.60×). Speedrun target 180 s.
- **Why:** wanted a sub-Threshold boss-rush map — Threshold is a single 600 HP Pumpkinhulk fight, Crown gives the player THREE smaller bosses to manage at once with totally different threat patterns (fire = run, frost = commit, slam = position). Fire and frost trails will overlap into a layered damage zone in the center, naturally pushing the fight to the perimeter where the standard boss patrols.
- **Files:** new `scenes/Crown.tscn`, `scenes/MainMenu.tscn` button, `scripts/main_menu.gd` wire, `scripts/achievements_panel.gd` roster, `scripts/game_state.gd` (SPEEDRUN_TARGETS 180 s + ARENA_MODS ultimate), `tests/test_citadel_loads.gd`.

### LOG-0167 [loop40/system] Two more daily modifiers

- **Action:** added FAMINE and GLASS to `DAILY_MODIFIERS`:
  - **FAMINE** — `daily_modifier_id() == "famine"` makes RelicShrine snap to spent-visual on `_ready` AND HealPatch sets `heal_amount = 0` so patches still spawn for visual consistency but never restore HP. Tests how the player handles a no-heal run.
  - **GLASS** — overrides `MAX_HP = 1` in `Player._ready` AFTER class/upgrade math, AND combat_manager picks up `daily_player_dmg_mult = 3.0` for triple base damage. Survival = no-hit play; rewarded by 3× kill speed.
- New `daily_modifier_id()` helper returns `""` when no daily is active (used for clean checks in shrine/heal/player code).
- **Why:** 3 modifiers felt too small a pool for daily replay. 5 keeps the rotation feeling fresh while staying well below "I've never seen this combo" levels. FAMINE punishes greedy shrine-route runs; GLASS rewards mechanical mastery.
- **Files:** `scripts/game_state.gd` (DAILY_MODIFIERS expansion + `daily_modifier_id` helper), `scripts/relic_shrine.gd` (FAMINE check in _ready), `scripts/heal_patch.gd` (FAMINE zero-heal), `scripts/player_controller.gd` (GLASS HP=1 override).

### LOG-0166 [loop40/system] Daily streak counter

- **Action:** new `daily_streak: int` and `daily_streak_last_date: String` fields persisted to save.cfg. `mark_daily_completed` now does:
  1. Skip if today already completed (avoid double-count)
  2. If yesterday's date string matches `daily_streak_last_date` → `streak += 1`
  3. Else if neither yesterday nor today → `streak = 1` (reset on gap)
  4. Update `daily_streak_last_date = today`
  5. Toast "DAILY STREAK · N days" if streak ≥ 2
- New `_yesterday_str()` helper computes via `Time.get_date_dict_from_unix_time(now - 86400)` so month/year rollovers are handled by the API. MainMenu daily button now shows `streak N` suffix when > 0.
- **Why:** completion tracking was binary (today: ✓/✗). Streak adds a "don't break the chain" hook for daily players, similar to Wordle / Duolingo, rewarding consistency without paywalls.
- **Files:** `scripts/game_state.gd` (daily_streak fields, mark_daily_completed streak math, `_yesterday_str` helper, save/load, reset_progress wipe), `scripts/main_menu.gd` (`_refresh_daily_button` streak suffix).

## 2026-05-10 — loop iter 39 — daily challenge, crucible

### LOG-0165 [loop39/scene] Crucible.tscn — one-of-each-type showcase (40th map)

- **Action:** 36 m circular dark disc (radius 18) with 2 concentric gold rings (mid r=9.4, outer r=18.0), 4 black 1.2×5×1.2 pillars at the corners ±9 for cover. Spawns SIX distinct enemy types simultaneously, one each, at distinct compass markers: Yaku (N), Warzombie (E), Survivor (W), MirrorZombie (S), Lobber (NE), SplitterZombie (SW). Each type at sane stats so the encounter reads as "field exam" not gauntlet — Mirror is HP 100 (highest non-boss), Splitter HP 85 will spawn 2 small Pumpkinhulks on death → ~8 final enemy count. Branch dead-center for a strategic mid-fight rest. Tier `expert` (1.15×/1.10×/1.40×). Speedrun target 130 s.
- **Why:** wanted a final non-boss benchmark map that exercises every enemy archetype shipped — the player has to manage the full skill stack (heavy on mirror, parry/cover on lobber, AOE/slam on splitter spawn, lock-on cycle on the rest) in a single arena. Useful as the daily challenge pool also exercises this kind of breadth.
- **Files:** new `scenes/Crucible.tscn`, `scenes/MainMenu.tscn` button, `scripts/main_menu.gd` wire, `scripts/achievements_panel.gd` roster, `scripts/game_state.gd` (SPEEDRUN_TARGETS 130 s + ARENA_MODS expert), `tests/test_citadel_loads.gd`.

### LOG-0164 [loop39/system] Daily challenge — date-seeded arena + modifier

- **Action:** new daily-challenge subsystem in GameState:
  - `DAILY_ARENAS` array of 10 mid-tier scene paths
  - `DAILY_MODIFIERS` array with 3 entries: BLOOD OATH (both deal +50% dmg), SWIFT (enemies +30% speed), TITAN (enemies +50% HP, −15% speed)
  - `daily_seed()` returns `Y*10000 + M*100 + D` from local time so all players on the same calendar day get the same challenge
  - `daily_arena_path()` and `daily_modifier()` use seeded RNGs (with offset 7919 on the modifier seed so arena/modifier aren't correlated)
  - `daily_active: bool` flag set true when the player clicks the daily button + cleared back to false on MainMenu re-entry
  - `daily_completed: Dictionary<date_str, arena_path>` persisted to save.cfg, marked by HUD on clear
- Zombie._ready multiplies HP/DMG/speed by the matching `daily_*_mult()` if `daily_active`. CombatManager picks up `daily_player_dmg_mult()` for BLOOD OATH's player-side bonus.
- New MainMenu `DailyButton` at top showing today's pick: `DAILY · <arena> · <modifier>` with "✓ done" suffix + green tint when completed today. Click sets `daily_active = true` and loads the chosen arena.
- HUD's clear-recording branch calls `gs.mark_daily_completed()` + fires a gold "DAILY CHALLENGE · CLEARED" toast on a daily clear.
- **Why:** the run loop had no time-anchored content — every play was the same. Daily challenge gives the game a "log in once a day" hook + uses existing arenas + tests the system the player already knows under unfamiliar modifier rules. Date-seeded means leaderboard chases against friends are possible.
- **Files:** `scripts/game_state.gd` (DAILY_ARENAS, DAILY_MODIFIERS, daily_*() helpers, daily_completed save/load, reset_progress wipe), `scripts/zombie.gd` (apply daily HP/DMG/speed at spawn), `scripts/combat_manager.gd` (apply daily player dmg mult), `scripts/hud.gd` (mark_daily_completed on clear), `scenes/MainMenu.tscn` (DailyButton), `scripts/main_menu.gd` (button wire + `_refresh_daily_button` + reset daily_active in `_ready`).

## 2026-05-10 — loop iter 38 — shrine persistence, vortex

### LOG-0163 [loop38/scene] Vortex.tscn — storm + antigrav layered (39th map)

- **Action:** 34×34 enclosed box room with sealed ceiling at y=14 + 4 walls implicit via the ceiling/floor stack. 2 tall pillars at NE/SW (1.4×14×1.4) acting as both visual columns and grav-flip anchors. Single AntigravZone (32×13×32, on 2.5s / off 5s — much shorter than Inversion's 3/4) covers the interior. Single StormZone (radius 14, interval 3.6 s, damage 18) drops cyan bolts during EITHER phase. 4 Yaku at the inner ring (HP 75, DMG 14, speed 2.8). Cool blue/indigo palette + thick fog. Tier `expert` (1.10×/1.10×/1.35×). Speedrun target 105 s.
- **Why:** wanted to compose the two existing vertical+positional systems (StormZone + AntigravZone) instead of shipping a new mechanic. Storm strikes during the float phase create a "where do I land" puzzle; on the floor phase, antigrav warning forces commitment to a vertical commit before the next strike. Shorter on/off makes the rhythm tense rather than predictable like Inversion.
- **Files:** new `scenes/Vortex.tscn`, `scenes/MainMenu.tscn` button, `scripts/main_menu.gd` wire, `scripts/achievements_panel.gd` roster, `scripts/game_state.gd` (SPEEDRUN_TARGETS 105 s + ARENA_MODS expert), `tests/test_citadel_loads.gd`.

### LOG-0162 [loop38/system] Shrine consumption persists across visits

- **Action:** new `consumed_shrines: Dictionary` in GameState — `{scene_path: Array[String]}` where the inner strings are the shrine's `NodePath` (so multiple shrines in the same scene track separately). New helpers `mark_shrine_consumed(scene, path)` and `is_shrine_consumed(scene, path)`. RelicShrine `_ready` now checks the registry — if a shrine was spent in a prior visit, jumps straight to `_mark_spent_visual()` (snap dim glow + zero light energy + `_spent = true`) so the prompt never reappears. On consumption, `_roll` calls `mark_shrine_consumed` after the existing fade tween. Persisted to `progress/consumed_shrines` in save.cfg, cleared by `reset_progress`.
- **Why:** shrines were re-rolling on every Branch rest in the same arena, which made Sanctuary effectively infinite buffs. Persistence means the player has to visit DIFFERENT arenas to get more shrine rolls, restoring the choice tradeoff intended by the slot-machine design.
- **Files:** `scripts/game_state.gd` (consumed_shrines field, helpers, save/load, reset wipe), `scripts/relic_shrine.gd` (load-time check + post-consume mark + new `_mark_spent_visual` helper).

## 2026-05-10 — loop iter 37 — boss roar variants, shrine weights, echo

### LOG-0161 [loop37/scene] Echo.tscn — every-threat-type arena (38th map)

- **Action:** 32 m circular violet/purple disc (radius 16) with concentric gold rings (inner r=4.9, outer r=16.0), 4 cardinal violet-emission pillars (1×6×1, energy 0.30) for cover from lobs but NOT mirrors. Spawns ONE of each major non-boss threat type at the same time: 2 MirrorZombies (HP 110, DMG 16) at N/S, 2 Lobbers (HP 80, DMG 14) at NE/SW, 2 SplitterZombies (HP 75, DMG 14) at NW/SE → 6 enemies, 12 after splits. Branch sits at exact center so the player has to fight outward THEN back. Tier `expert` (1.20×/1.15×/1.40×). Speedrun target 120 s.
- **Why:** wanted a single arena that forces the player to use EVERY combat-system upgrade we've shipped — heavy attacks on Mirrors, parry/cover-pillar on Lobbers, AOE/slam on Splitter spawnlings, lock-on cycle to manage 12 simultaneous targets. Acts as a mid-game capstone before Threshold.
- **Files:** new `scenes/Echo.tscn`, `scenes/MainMenu.tscn` button, `scripts/main_menu.gd` wire, `scripts/achievements_panel.gd` roster, `scripts/game_state.gd` (SPEEDRUN_TARGETS 120 s + ARENA_MODS expert), `tests/test_citadel_loads.gd`.

### LOG-0160 [loop37/system] Multi-shrine weighted rolls

- **Action:** RelicShrine `_roll` swapped from `randi() % 6` uniform to weighted-cumulative-sum sampling. New weights table totaling 100: `wrath 18, sync 18, veil 18, marrow 18, catalyst 8, runes 20`. Catalyst is deliberately rare (~1-in-12) since it's the strongest combat buff (2× runes for 5 kills); runes is now slightly more likely than any single relic so unlucky shrine hunts still feel rewarding.
- **Why:** uniform 6-sided rolls made shrines feel slot-machine-flat. Weighting flips the math so the player has a felt-rare "jackpot" outcome (Catalyst) and a frequent-but-acceptable consolation (rune payout) — same shrine, different anticipation curve.
- **Files:** `scripts/relic_shrine.gd`.

### LOG-0159 [loop37/audio] Per-boss roar SFX variants

- **Action:** added 3 new generated samples to SfxBank: `boss_roar_low` (Warzombie / FireTrail — 1.10s, 70→45 Hz with vibrato, gain 1.05), `boss_roar_high` (Skeletonzombie — 0.70s, 540→280 Hz with vibrato, gain 0.78), `boss_roar_mid` (Pumpkinhulk / FrostTrail — 0.95s, 130→80 Hz, gain 0.95). HUD `_bind_boss` now plays the music sting AND a roar selected by lowercased FBX-stem heuristic — `"warzombie"` → low, `"skeletonzombie"` → high, `"pumpkinhulk"` → mid, anything else falls back to the original generic `boss_roar`.
- **Why:** every boss intro previously played the SAME stinger sound regardless of model. Variants give each boss a recognizable arrival fingerprint so blind audio cues match the visual — important for accessibility and replay watching.
- **Files:** `scripts/sfx_bank.gd` (3 new streams), `scripts/hud.gd` (roar selection in `_bind_boss`).

## 2026-05-10 — loop iter 36 — mirror zombie, endless boards, mirage

### LOG-0158 [loop36/scene] Mirage.tscn — mirror-fight arena (37th map)

- **Action:** 34×34 dark floor with 4 tall thin mirror pillars (0.5×8×4, metallic 0.85, blue-tinted emission) at the four off-center positions (±8, ±8) — 2 axis-aligned, 2 rotated 90° to fragment sightlines. Cool-blue sky + light fog (density 0.018). Single RelicShrine at exact center as a bait — rolling a Wrath there before engaging mirrors gives a 35% damage boost that meaningfully changes the fight. Spawns 4 MirrorZombies at the cardinals (HP 90, DMG 15, speed 2.6) + 2 weak Yaku at NE/SW corners as fast harassers (forces the player to combo carefully). Fixed a typo: `light_color_energy` → `light_energy` on the central HallLight. Tier `expert` (1.10×/1.10×/1.30×). Speedrun target 100 s.
- **Why:** wanted a map that punishes mash-spamming combos and rewards charge management. The mirror pillars also play into the visual theme — even though they don't actually reflect rendering, the metallic blue emission reads as a hall of mirrors, and the rotated cross pattern fragments the camera so the player can't see all 4 mirrors at once.
- **Files:** new `scenes/Mirage.tscn`, `scenes/MainMenu.tscn` button, `scripts/main_menu.gd` wire, `scripts/achievements_panel.gd` roster, `scripts/game_state.gd` (SPEEDRUN_TARGETS 100 s + ARENA_MODS expert), `tests/test_citadel_loads.gd`.

### LOG-0157 [loop36/system] Endless top-5 boards for round-based maps

- **Action:** new `endless_boards` Dictionary in `game_state.gd` — `{path: Array[int]}` sorted desc, capped at 5. `record_round` (called by WaveDirector at the end of each Abyss boss round) now both updates `max_rounds[path]` AND appends to `endless_boards[path]`, sorted, capped, saved. New entry in `save_now` + `load_save` for the dict. `reset_progress` clears both. AchievementsPanel renders an `endless top: R12  R10  R8  ...` row beneath the time leaderboard for any arena that has endless data (currently only Abyss in practice).
- **Why:** `max_rounds` only stored a single best — the player couldn't see "I keep hitting R8 then dying" patterns vs. "I had one lucky R20 run". Top-5 reveals the run distribution, which matters for endless modes where consistency + improvement curve is the meta.
- **Files:** `scripts/game_state.gd` (endless_boards field + record_round update + save/load + reset), `scripts/achievements_panel.gd` (endless row).

### LOG-0156 [loop36/enemy] MirrorZombie — reflective armor variant

- **Action:** new `scripts/mirror_zombie.gd` extends Zombie. Override `take_damage`: if `knockback_strength <= 0.0` (combat_manager only sets knockback on heavy/charged/slam, ≥ 6.0), reflect `damage * 0.30` back at the player as chip with the mirror as `from_pos` so the HUD damage arrow points at the mirror, parry SFX, cyan spark. The mirror itself takes ZERO damage. Heavy/charged/slam swings call `super.take_damage` for normal handling. Mirror palette tinted pale silver-blue (`(1.10, 1.15, 1.30)` lit, `(0.85, 0.95, 1.30)` rim 1.45, outline 0.030 + cool-blue color) so they read as armored on sight. New `scenes/MirrorZombie.tscn` mirrors base Zombie collision/nav/hitbox layout.
- **Why:** the existing roster could be cleared by spam-clicking LMB. Mirrors force the player to USE the depth of the combat system — heavy attack, charged release, or slam — or get punished for mashing. Combined with iter 33's lock-on cycle, this makes mixed crowds (Mirage spawns 4 mirrors + 2 Yaku) require target-prioritization play.
- **Files:** new `scripts/mirror_zombie.gd`, new `scenes/MirrorZombie.tscn`.

## 2026-05-10 — loop iter 35 — relic shrine, heal patch, reprise hud, sanctuary

### LOG-0155 [loop35/scene] Sanctuary.tscn — recovery arena (36th map)

- **Action:** 32 m circular pale-gold disc (radius 16) with concentric rings (inner r=5.4, outer r=16.0), warm sunset palette (`(1.10, 0.95, 0.62)` directional + `(1.30, 0.95, 0.55)` central omni). 3 RelicShrine instances at N, E, W — each can be interacted with once for a random buff. 4 HealPatch instances at the four sub-cardinal positions (±5, ±5) for in-fight HP recovery. Light enemy pressure: 3 Yaku (HP 50, DMG 10, slower at 2.4) at the outer ring. Branch placed at the very center so the player can rest, browse upgrades, AND consume shrines without traveling. Portal `requires_clear = false` — pure recovery space, can leave anytime. Tier `novice` (0.85×/0.85×/0.85×). Speedrun target 60 s.
- **Why:** the run loop was missing a low-pressure breather between Hatchery/Hollow grinds. Sanctuary lets the player CHOOSE whether to chase a buff (slot-machine shrines), top off HP, OR just kill the 3 weak Yaku for cheap runes — all without dying to a chip mechanic. The sub-1.0 ARENA_MODS keep this from being a rune farm.
- **Files:** new `scenes/Sanctuary.tscn`, `scenes/MainMenu.tscn` button, `scripts/main_menu.gd` wire, `scripts/achievements_panel.gd` roster, `scripts/game_state.gd` (SPEEDRUN_TARGETS 60 s + ARENA_MODS novice), `tests/test_citadel_loads.gd`.

### LOG-0154 [loop35/feel] HUD REPRISE indicator

- **Action:** new `RepriseLabel` text Label centered slightly below HP/STA bars. HUD `_process_reprise()` reads `player._free_jump_charges` (which is set by the slam-jump refund from iter 33) — if > 0, snaps modulate to opaque green; otherwise lerps alpha back to 0 over a few frames. Lives in the same `_process` chain as the new `_process_lock_reticle`.
- **Why:** REPRISE was fully invisible — the only feedback was the jump itself succeeding mid-air. Now the player gets a 0.7s window where the HUD literally says they have a free jump available, which both surfaces the mechanic AND reduces the "did the slam count" anxiety after a hit.
- **Files:** `scenes/HUD.tscn` (RepriseLabel node), `scripts/hud.gd` (`_process_reprise` + call site).

### LOG-0153 [loop35/system] HealPatch — pickupless HP regen tile

- **Action:** new `scripts/heal_patch.gd` Area3D mirroring FirePatch but inverted. Heals 6 HP every 0.6 s while the player overlaps via `heal_partial(amount, 0)` if available, else direct hp clamp + signal emit. Lifetime 6 s with parallel material/light fade tweens, then queue_free. Green spark per tick at player chest height. Use case: drop in heavy maps where the player needs to commit to a hostile floor zone for HP — different from HealOrb (one-shot pickup) since it rewards STAYING in the zone briefly.
- **Files:** new `scripts/heal_patch.gd`, new `scenes/HealPatch.tscn`.

### LOG-0152 [loop35/system] RelicShrine — single-use random-buff dispenser

- **Action:** new `scripts/relic_shrine.gd` StaticBody3D + interact Area3D. Walk in, press E, rolls one of 6 outcomes uniformly: `wrath / sync / veil / marrow / catalyst / runes` (the `runes` payout defaults to +25). Plays portal SFX at -2 dB + spawns a violet HitSpark above the shrine. After consumption, modulates the glow mesh dim (`(0.30, 0.30, 0.32)`) and tweens the omni light energy to 0 over 0.6 s, blocks re-trigger via `_spent` flag. New `scenes/RelicShrine.tscn` with violet emission cube + sphere interact area.
- **Why:** every relic was previously gated behind UpgradeMenu (rune cost). Shrines add a free, randomized way to get one — you can build a strategy around stacking shrine visits across an arena rotation, but the random roll keeps it from being deterministic optimization.
- **Files:** new `scripts/relic_shrine.gd`, new `scenes/RelicShrine.tscn`.

## 2026-05-10 — loop iter 34 — lock reticle, frost trail, hollow

### LOG-0151 [loop34/scene] Hollow.tscn — frost boss arena (35th map)

- **Action:** 36 m circular pale-blue disc (radius 18) with 4 cardinal frost pillars (1.2×6×1.2 with cyan emission tint), thick frost fog (density 0.024, color `(0.62, 0.78, 1.0)`). Two SlipPatch zones (6×1.6×6, intensity 0.55) at NE and SW for compounding ice with the boss's frost trail. Single FrostTrailBoss Pumpkinhulk (HP 280, DMG 26, speed 2.2 — slower than Drowned's FireTrail since the trail itself slows you, layering threat). 2 Yaku harassers at the cardinal east/west spawn corners. Cool-blue OmniLight at center (energy 1.6). Tier `expert` (1.20×/1.10×/1.35×). Speedrun target 100 s.
- **Why:** wanted a frost-themed sibling to Drowned that uses the *same* trail-boss pattern but stacks with the slip mechanic — every patch the boss drops becomes both a chip-damage zone AND an ice rink. Forces the player to fight from positions they'd normally stay clear of, since the boss's trail eventually fills the whole arena.
- **Files:** new `scenes/Hollow.tscn`, `scenes/MainMenu.tscn` button, `scripts/main_menu.gd` wire, `scripts/achievements_panel.gd` roster, `scripts/game_state.gd` (SPEEDRUN_TARGETS 100 s + ARENA_MODS expert), `tests/test_citadel_loads.gd`.

### LOG-0150 [loop34/enemy] FrostTrailBoss + FrostPatch hazard

- **Action:** new `scripts/frost_patch.gd` Area3D — mirrors FirePatch's distance-based fade-out (lifetime 4.5s with parallel material/light tweens), but on enter ALSO sets `player.slip_intensity = max(current, 0.45)`, and on exit / self-destruct restores to 0.0 so the player isn't permanently chilled by a despawned patch. Damage tick 3 every 0.55s. Cyan disc + omni light. New `scripts/frost_trail_boss.gd` extends Zombie — same distance-driven drop pattern as FireTrailWarzombie (drops every 1.6 m moved, slightly tighter than fire's 1.8 m so the trail covers more ground). New `FrostPatch.tscn` and `FrostTrailBoss.tscn` (groups `["zombie", "boss", "frost_trail"]`).
- **Why:** the Zombie roster was light on COLD threats — only the slip mechanic and FloodZone touched cool palettes. A frost mini-boss extends the existing trail-pattern to a different thematic axis without inventing new mechanics, and the slip side-effect makes the chip damage feel different from fire (chip + escape = fire; chip + commit = frost).
- **Files:** new `scripts/frost_patch.gd`, new `scripts/frost_trail_boss.gd`, new `scenes/FrostPatch.tscn`, new `scenes/FrostTrailBoss.tscn`.

### LOG-0149 [loop34/ux] Lock-on screen-space reticle

- **Action:** new `LockReticle` ◇ Label on HUD anchored at top-left (offsets recomputed every frame). HUD `_process_lock_reticle()` reads `player.lock_target`, projects its position+1m world coords through `Camera3D.unproject_position` to screen pixels, repositions the reticle, and pulses alpha at ~6 Hz. Hides cleanly when no target, or when target is behind camera (skip if `to_t.dot(-cam.basis.z) <= 0.05`). Uses `lerp` smoothing on the alpha so target swaps don't pop.
- **Why:** lock-on cycle from iter 33 needs visual confirmation — without a reticle, in a Hatchery/Marsh-density crowd the player can't tell which zombie they just cycled to. The on-target ◇ also provides an aiming reference for camera-relative attacks.
- **Files:** `scenes/HUD.tscn` (LockReticle node), `scripts/hud.gd` (`_process_lock_reticle` + call from `_process`).

## 2026-05-10 — loop iter 33 — lock-cycle, slam-jump, aerial

### LOG-0147 [loop33/scene] Aerial.tscn — slam-platform vertical map (34th map)

- **Action:** 20×20 ground floor + 4 stair-stacked 5×5 gold platforms ascending NE/SW/NE/SW at y=4/7/10/13. One Yaku perches on each platform (HP 65, DMG 14). Single Skeletonzombie ranged at ground center pressuring the player to keep moving up. New WindZone updraft (push y=+13, 2.5×14×2.5 column at +z=8) lets the player launch back to high ground if they fall — preserves the puzzle without forcing a reset. Pale-blue sky + light wisps of cloud-fog (density 0.014). Portal sits ON the top platform at y=13.5. Tier `veteran` (1.00×/1.00×/1.20× — pure positioning challenge, no enemy boost). Speedrun target 75 s.
- **Why:** the new mid-air slam from iter 32 had no map that REWARDED slam-into-cluster play — Aerial is built around it. The intended flow: jump from low platform → slam onto Yaku on next platform → kill triggers REPRISE → free jump to next platform mid-air → slam again. Wind column gives a reset path so a botched slam doesn't void the run.
- **Files:** new `scenes/Aerial.tscn`, `scenes/MainMenu.tscn` button, `scripts/main_menu.gd` wire, `scripts/achievements_panel.gd` roster, `scripts/game_state.gd` (SPEEDRUN_TARGETS 75 s + ARENA_MODS veteran), `tests/test_citadel_loads.gd`.

### LOG-0146 [loop33/feel] Slam-kill grants 0.7s mid-air jump refund

- **Action:** Player got a `_free_jump_charges` int + `_free_jump_time` cooldown + `FREE_JUMP_WINDOW = 0.7s` constant. `_resolve_slam` now tracks `killed_count` by capturing each zombie's `hp` BEFORE `take_damage` and checking for the `state == DEAD or hp <= 0` transition AFTER. If killed_count > 0: charges = 1, time = 0.7, gold REPRISE toast fires. The jump check (line ~146) now reads `(pre_on_floor or _free_jump_charges > 0)` and consumes a charge only when used airborne. A small green spark drops at the foot on each consumed reprise jump so the player can read it.
- **Why:** the slam felt isolated — one big swing and you're back on the floor. Refund makes it a chainable rhythm: slam → kill → relaunch → slam, similar to Bayonetta's witch-time follow-ups. The 0.7 s window forces commitment (you can't bank charges) but is forgiving enough that "did I land it" reads naturally.
- **Files:** `scripts/player_controller.gd` (free-jump fields, jump check expansion, slam-kill counter + refund grant in _resolve_slam).

### LOG-0145 [loop33/system] Lock-on cycles to next target

- **Action:** rewrote `lockon_controller.gd` around a shared `_candidates()` helper that returns scored (zombie, score) pairs sorted descending — same scoring as before (`-distance + dot_fwd * 4.0` with cone + range gates). Tap `lock_on` while unlocked → `_acquire()` picks `arr[0]`. Tap while ALREADY locked → `_cycle()` finds the current target's index in the candidate list and `_set_target(arr[(idx + 1) % size])`. If only one valid candidate, second tap releases (preserves the toggle-off feel for solo encounters). If current isn't in the list anymore (left the cone), pick the new top instead of cycling.
- **Why:** Hatchery + Marsh post-iter-31 ship 6+ zombies on screen at once and the old "second tap = release" was forcing the player to constantly re-acquire when fighting clustered enemies. Cycle keeps the lock active and just rotates targets, matching Souls/Sekiro convention.
- **Files:** `scripts/lockon_controller.gd` (extracted `_candidates`, replaced `_acquire` body, added `_set_target` + `_cycle`).

## 2026-05-10 — loop iter 32 — air slam, marsh, tutorial line

### LOG-0144 [loop32/scene] Marsh.tscn — slip + chip combo arena (33rd map)

- **Action:** 36×36 dark green floor with 2 raised brown root rails (2×0.6×8 m) at ±8 x giving the player walkways above the chip pool. Two SlipPatch Area3Ds (8×1.6×8, intensity 0.60 — half Glacier strength) at z=±10 simulating mossy ground. Single static ChipPool — re-uses FloodZone with `low_y=high_y=0.55` and `period=99` so it never moves; damage 4 every 0.6 s while overlapping the 34×34 area AND below the surface. 3 SplitterZombies (Pumpkinhulk, HP 80, DMG 16, speed 2.2) at the inner ring + 2 Yaku at the outer corners for kite pressure. Pale green sky + thicker fog (density 0.026). Tier `veteran` (1.05×/1.05×/1.20×). Speedrun target 90 s.
- **Why:** wanted a map that **composed** existing systems instead of introducing new ones. Marsh hits 4 mechanics at once (slip, chip, splitters, kite Yaku) but doesn't ship a single new script. Validates that the system-extraction work in earlier iters (FloodZone re-use, SlipZone re-use, SplitterZombie) actually pays off as an authoring tool — Marsh.tscn is just composition.
- **Files:** new `scenes/Marsh.tscn`, `scenes/MainMenu.tscn` button, `scripts/main_menu.gd` wire, `scripts/achievements_panel.gd` roster, `scripts/game_state.gd` (SPEEDRUN_TARGETS 90 s + ARENA_MODS veteran), `tests/test_citadel_loads.gd`, `scenes/HUD.tscn` (tutorial-line slam mention).

### LOG-0143 [loop32/feel] HUD tutorial line mentions slam

- **Action:** appended `LMB mid-air → SLAM` to the tutorial line so first-run players discover the mechanic without having to consult docs. The tutorial autofades after 6s; this just adds 26 chars to the existing run-on string.
- **Files:** `scenes/HUD.tscn`.

### LOG-0142 [loop32/system] Mid-air slam attack

- **Action:** new player ability — pressing LMB while airborne (and not already attacking) triggers `_start_slam`:
  1. `is_slamming = true`, `is_invincible = true`, hurtbox monitoring deferred-off
  2. Drains `SLAM_STAMINA_COST = 35`
  3. Zeroes horizontal velocity, sets `velocity.y = -28` (faster than gravity terminal)
  4. Cyan spark + dodge SFX
- `_physics_process` checks `is_slamming` AFTER the dodge branch and BEFORE the input movement branch — when slamming, only `_tick_slam` runs (maintains the dive speed regardless of gravity, drips cyan sparks at 35% chance per frame), then `move_and_slide()`, then a re-check of `is_on_floor()`. On floor contact: `_resolve_slam` runs.
- `_resolve_slam`: clears slamming flags + hurtbox, computes damage as `(BASE_DAMAGE + dmg_level*step) * 0.60 * class_dmg_mult`, iterates every Zombie in tree, applies damage + horizontal knockback (6 m/s away from the player) to those within `SLAM_RADIUS = 3.0`, draws an 8-spoke amber spark ring at the impact radius, plays heavy_hit SFX, shakes camera 0.22.
- **Why:** combat had no air-to-ground option — jumping was purely defensive. Slam adds a vertical-axis commit move that's stamina-expensive (so it's not spammy) but rewards reading enemy clusters from above, especially in maps like Atrium (jump-cross + slam on a Yaku group) and Inversion (use the antigrav float to set up a ceiling slam).
- **Files:** `scripts/player_controller.gd` (constants + is_slamming flag + slam branch in _physics_process + _start_slam/_tick_slam/_resolve_slam helpers).

## 2026-05-10 — loop iter 31 — splitter, streak glow, hatchery

### LOG-0141 [loop31/scene] Hatchery.tscn — splitter brood arena (32nd map)

- **Action:** 34 m circular dark disc (radius 17) with concentric gold rings (inner r=4.4, outer r=17.0), 4 short pillars at the cardinal (1×4.5×1, height 4.5 m), magenta-pink atmosphere (sky horizon `(0.45, 0.18, 0.30)`, fog `(0.62, 0.30, 0.45)`, central light `(1.4, 0.45, 0.85)` energy 1.8). Spawns 6 SplitterZombies (Pumpkinhulk model, HP 95, DMG 18, speed 2.4) at the outer ring. Each split spawns 2 small Pumpkinhulks (HP 24, DMG 8, speed 3.6) → 12 zombies post-split. Tier `expert` (1.10×/1.10×/1.40× — high rune mult since the kill count is double the visible enemy count). Speedrun target 120 s.
- **Why:** the existing roster topped out at ~14 simultaneous non-boss zombies (perf cap). Hatchery uses splitters to STAY UNDER that cap while keeping kill count high — 6 splitters become 6 splitters + 12 spawnlings only as the player kills them, so the live count never spikes above ~15 even in worst-case timing. The combo + AOE-friendly map this iter's been missing.
- **Files:** new `scenes/Hatchery.tscn`, `scenes/MainMenu.tscn` button, `scripts/main_menu.gd` wire, `scripts/achievements_panel.gd` roster, `scripts/game_state.gd` (SPEEDRUN_TARGETS 120 s + ARENA_MODS expert), `tests/test_citadel_loads.gd`.

### LOG-0140 [loop31/feel] Boss-streak outline glow on player

- **Action:** new `CelShadeApplier.set_outline_thickness(root, t)` static — walks the mesh tree and sets the `outline_thickness` shader uniform on every `material_overlay` (the inverted-hull outline pass). `hud._on_streak_changed` now also computes `clamp(0.025 + streak * 0.006, 0.025, 0.060)` and applies it to every child of the player's `ModelContainer`. Streak 0 → 0.025 (default); streak 5 → 0.055 (visibly thicker silhouette); streak 6+ → capped at 0.060.
- **Why:** the boss-streak rune bonus was invisible during play — only the streak label showed it. Outlining the player progressively gives a permanent on-body visual that other replays / spectators can read at a glance, and it ties into the existing inverted-hull outline already shipped with cel-shading so no new rendering path is needed.
- **Files:** `scripts/cel_shade_applier.gd` (set_outline_thickness static), `scripts/hud.gd` (_on_streak_changed — also adjusts player outline).

### LOG-0139 [loop31/enemy] Splitter zombie variant

- **Action:** new `scripts/splitter_zombie.gd` extends Zombie. In `_ready`, super + `died.connect(_on_self_died)`. Handler instantiates `spawnling_count` (default 2) vanilla Zombie scenes at radial offsets ±0.4 rad jitter, sets their hp/damage/move_speed BEFORE add_child so `_max_hp` snapshot uses the smaller stats, inherits the splitter's `fbx_path` so visuals match, applies a soft pink palette (`(1.05, 0.92, 1.00)` lit) to flag them as "spawn". `_has_split` flag prevents double-fire on edge-case multi-emit. Spawnlings use the BASE Zombie script — no recursive splitting. Cracking SFX (heavy_hit at -2 dB) + magenta HitSpark on split.
- **Why:** the enemy roster had no chain-reaction unit. Splitters create dynamic threat density without spiking the live-zombie cap (since the parent dies before the children spawn). Sets up future arenas like Marsh, Spore Caverns, etc.
- **Files:** new `scripts/splitter_zombie.gd`, new `scenes/SplitterZombie.tscn`.

## 2026-05-10 — loop iter 30 — antigrav, inversion, per-difficulty boards

### LOG-0138 [loop30/scene] Inversion.tscn — antigrav arena (31st map)

- **Action:** enclosed 30×30 box room with sealed floor + ceiling at y=14 + 4 walls (the sealed top is what the player slams into during gravity invert). Two 11 m gold pillars at NE/SW corners with ranged Skeletonzombie turrets perched on top (y=11.4) so the player has to FLOAT UP to reach them. Single AntigravZone covers the full interior (28×13×28), cycle 4 s OFF / 3 s ON, lift_force 22 m/s/frame > GRAVITY 18. 3 Yaku at floor center pressuring melee. Purple/violet sky + magenta fog. Tier `expert` (1.15×/1.10×/1.30×). Speedrun target 85 s.
- **Why:** the antigrav cycle creates a vertical-axis fight rhythm — kill ground melee → grav flips → float up to swing at turrets → grav flips back → repeat. Toast on every toggle ("GRAVITY INVERTED · rise" / "GRAVITY RESTORED · fall") gives a 0.4 s pre-warning before the player needs to commit to the next vertical move.
- **Files:** new `scenes/Inversion.tscn`, `scenes/MainMenu.tscn` button, `scripts/main_menu.gd` wire, `scripts/achievements_panel.gd` roster, `scripts/game_state.gd` (SPEEDRUN_TARGETS 85 s + ARENA_MODS expert), `tests/test_citadel_loads.gd`.

### LOG-0137 [loop30/system] Per-difficulty leaderboards

- **Action:** `leaderboards` dict format changed from `{path: Array}` to `{path: {difficulty_id: Array}}`. `record_clear_time` now keys the board by the current `difficulty_id` so an Easy run only competes against other Easy runs. Backward-compat: legacy Array entries are migrated into `{"standard": <legacy>}` on first read in either record_clear_time OR achievements_panel display. AchievementsPanel renders one row per non-empty difficulty (easy=green, standard=blue, cruel=red), each labeled with the difficulty name.
- **Why:** the same map run on Easy was previously polluting the same leaderboard as Cruel runs — easy times always won, making Cruel scores invisible. Per-difficulty boards turn each tier into its own leaderboard chase.
- **Files:** `scripts/game_state.gd` (record_clear_time), `scripts/achievements_panel.gd` (display split).

### LOG-0136 [loop30/system] AntigravZone (periodic gravity-invert push)

- **Action:** new `scripts/antigrav_zone.gd` Area3D — internal cycle (`fmod(_t, on_period + off_period) < on_period`) toggles `_is_on`. While ON AND player is overlapping, every physics frame it adds `lift_force` (default 22) to `player.external_velocity.y`. Player's `_physics_process` now consumes `external_velocity.y` (previously only x/z) and zeroes it after applying. Net rise per second = `lift_force - GRAVITY = 4 m/s`, so a 13 m room ceiling is reached in ~3 s (matches `on_period`). Toast fires on every toggle through `gs.notify`.
- **Why:** wanted a non-floor, non-projectile threat that completely re-shapes the spatial play. Implementing as an upward-push instead of a true `up_direction` swap keeps the player's existing floor detection / jump / dodge logic intact — the only physics change is `external_velocity.y` now flowing through, which costs zero on maps without an AntigravZone.
- **Files:** new `scripts/antigrav_zone.gd`, `scripts/player_controller.gd` (consume external_velocity.y).

## 2026-05-10 — loop iter 29 — damage arrow, fire trail, flood, drowned

### LOG-0135 [loop29/scene] Drowned.tscn — flooding boss arena (30th map)

- **Action:** 36×36 dark stone disc, 3 raised gold safe pads (5×5×1.5) at NW (−10,−10), Center (0,0), SE (+10,+10) — top of pad sits at y≈1.3, above the flood's `high_y=1.7`. **wait** — flood `high_y=1.7` actually drowns the SafePadCenter top (1.3); player needs to jump or tank chip damage at peak. Two stationary Skeletonzombie ranged shooters perched on the NW + SE corner safe pads. Single FireTrailBoss Warzombie (HP 240, DMG 24, speed 2.4, in `boss` group so it gets the HUD intro) spawns at center pad. Cool blue sky + blue fog. Tier `expert` (1.20×/1.10×/1.35×). Speedrun target 110 s.
- **Why:** combines THREE pressure systems in one map — flood (vertical avoidance), fire trail (horizontal avoidance), ranged (positioning). The raised safe pads give the player rest *until the water rises past them*, forcing a moving fight. Boss leaves a fire trail that floats above the floor visually but at y=0 mechanically, so even when submerged the trail still threatens the player at the next ebb.
- **Files:** new `scenes/Drowned.tscn`, `scenes/MainMenu.tscn` button, `scripts/main_menu.gd` wire, `scripts/achievements_panel.gd` roster, `scripts/game_state.gd` (SPEEDRUN_TARGETS 110 s + ARENA_MODS expert), `tests/test_citadel_loads.gd`.

### LOG-0134 [loop29/system] FloodZone — periodically rising water

- **Action:** new `scripts/flood_zone.gd` Node3D — a horizontal water plane child (`Plane`) plus a wide Area3D child (`Area`) covering the floor footprint. The plane y-position lerps between `low_y` and `high_y` via `(1 - cos(t/period * 2π)) / 2` so motion eases at the apex (slow) and accelerates through the middle. While the player overlaps the Area3D, ticks at 0.6 s and damages them (8 HP default) ONLY IF their `global_position.y < plane.global_position.y - 0.2` — meaning a player standing on a raised platform inside the flood Area is safe until water actually rises past their feet.
- **Why:** wanted a vertical-axis hazard that pressures the player to seek high ground. The Area3D + per-tick y-comparison decouples "is the water hostile" from "is the player in the swamp's footprint" — placing the Drowned safe pads inside the Area but tall enough that they're dry until peak.
- **Files:** new `scripts/flood_zone.gd`.

### LOG-0133 [loop29/enemy] FireTrailWarzombie + FirePatch hazard

- **Action:** new `scripts/fire_patch.gd` Area3D — drops orange disc + omni light, ticks 4 damage every 0.5 s while overlapping the player, fades out via parallel material/light tweens over `lifetime` (default 4 s), queue_frees. New `scripts/fire_trail_warzombie.gd` extends Zombie — in `_physics_process` (after `super`), if it's moved `trail_step` (default 1.8 m) from its last drop point, instantiates a FirePatch at floor y=0. New `scenes/FirePatch.tscn` and `scenes/FireTrailBoss.tscn` (the latter sized as a full boss, in groups `["zombie", "boss", "fire_trail"]`).
- **Why:** existing zombies all attacked at one point in space (melee range or ranged shot). A trail enemy makes their MOVEMENT itself a threat, which means kiting now has chip-damage cost and the player has to manage where the boss has been, not just where it is.
- **Files:** new `scripts/fire_patch.gd`, new `scripts/fire_trail_warzombie.gd`, new `scenes/FirePatch.tscn`, new `scenes/FireTrailBoss.tscn`.

### LOG-0132 [loop29/ux] HUD damage direction arrow

- **Action:** Player's `take_damage(amount, from_pos: Vector3 = Vector3.ZERO)` now takes an optional source position and emits a new `damage_taken(from_pos, amount)` signal AFTER parry/i-frame filtering (so dodged hits don't ping the arrow). HUD listens via `_on_damage_taken`:
  1. Grab the active Camera3D from viewport (skip if none, e.g. boss intro)
  2. Compute camera-local `right = to_src.dot(basis.x)` and `forward = -to_src.dot(basis.z)`
  3. `ang = atan2(right, fwd) - π/2` so 0 = up on screen
  4. Position the new `DamageArrow` Label at `(cos(ang), sin(ang)) * 220 px` from screen center, rotated `ang + π/2` so the ▲ tip points outward at the source
  5. Tween modulate alpha 0 → 0.85 → 0 over 0.10 + 0.30 + 0.30 s. Color uses `gs.danger_color()` (honors colorblind palette)
- All damage callers updated to pass `global_position`: Zombie melee hit, Projectile body_entered, Pendulum HurtArea, Lobber strike center (the AOE, not the lobber), StormZone strike center, FirePatch tick.
- **Why:** off-screen lobbers + storm strikes frequently hit the player without warning ("where did THAT come from?"). The radial arrow gives a 0.4 s read-time on the source so the player can pivot the camera before the next hit.
- **Files:** `scripts/player_controller.gd` (signal + take_damage signature + emit), `scripts/zombie.gd`, `scripts/lobber_zombie.gd`, `scripts/storm_zone.gd`, `scripts/projectile.gd`, `scripts/pendulum.gd` (callers), `scenes/HUD.tscn` (DamageArrow node), `scripts/hud.gd` (`_on_damage_taken` handler).

## 2026-05-10 — loop iter 28 — classes, lobber interrupt, atrium

### LOG-0131 [loop28/scene] Atrium.tscn — wrecking-ball gauntlet (29th map)

- **Action:** narrow 14×38 stone hall along z-axis. 3 swinging Pendulum balls hang from overhead beams at z=−10/−3/+4 with phases 0.0/1.4/0.7 (so they're never all at center simultaneously). Six wall pillars + 3 horizontal overhead beams frame the hall. Spawns 3 Yaku at the far end (HP 65, DMG 14, speed 2.6) so the player can't just speedrun by sprinting through pendulums — they have to hold position briefly to engage. Branch + portal at opposite ends. Tier `veteran`. Speedrun target 65 s.
- **Why:** wanted timed-crossing platforming that doesn't depend on platforms or jumps. The phase offsets create a rolling rhythm — sprint/wait/sprint/wait/fight — which reads differently from every other map's sustained-pressure model.
- **Files:** new `scenes/Atrium.tscn`, new `scenes/Pendulum.tscn`, new `scripts/pendulum.gd`, `scenes/MainMenu.tscn` button, `scripts/main_menu.gd` wire, `scripts/achievements_panel.gd` roster, `scripts/game_state.gd` (SPEEDRUN_TARGETS 65 s + ARENA_MODS veteran), `tests/test_citadel_loads.gd`.

### LOG-0130 [loop28/system] Pendulum hazard

- **Action:** new `scripts/pendulum.gd` extends AnimatableBody3D — sin-driven angle around z over `period` seconds, sweeping ±`amplitude_deg` (default 60°). Position is recomputed each physics frame as `(pivot.x + sin(ang)*radius, pivot.y - cos(ang)*radius, pivot.z)` where radius = pivot.y, so the ball always hangs straight down at angle 0. New `scenes/Pendulum.tscn` is the AnimatableBody3D + sphere collision + hurt Area3D (radius 1.25, mask=2 player layer). On player overlap: deals `damage` (default 18), shoves the player along world-x in the ball's current travel direction by `shove_strength` (12), HitSpark, heavy_hit SFX. The CharacterBody3D pickup ability of AnimatableBody3D means standing on the ball's top would carry the player — handy if a player ever managed to land on one.
- **Why:** existing platform hazards (HazardTile, FragileTile, WindZone) were all FLOOR-driven. A pendulum threatens the head-height crossing path, which is a new spatial axis of pressure and uses the existing knockback channel (`external_velocity`) cleanly.
- **Files:** new `scripts/pendulum.gd`, new `scenes/Pendulum.tscn`.

### LOG-0129 [loop28/feel] Lobber strike interrupt

- **Action:** Lobber now tracks its `_active_strike_disc / _active_strike_puck / _active_strike_timer / _active_strike_callable` per cast. Override of `Zombie.take_damage`: if either the disc or puck is still alive (windup hasn't resolved), call `_cancel_strike()` BEFORE calling `super.take_damage(...)`. Cancel: disconnect the timeout callback so the strike doesn't fire, fade both disc + puck over 0.18–0.20 s + queue_free, spawn a cyan HitSpark above the lobber, play parry SFX at −3 dB.
- **Why:** before this change a lobber casting at point-blank could be killed mid-windup but the strike STILL landed (the timer's callback had no link to the lobber's life). This fixes both the "I killed it but still ate damage" feels-bad AND adds a real reason to push lobbers in melee instead of ignoring them — a well-timed sword poke nullifies their next bomb.
- **Files:** `scripts/lobber_zombie.gd`.

### LOG-0128 [loop28/system] Player classes (Drifter / Vanguard / Nimble)

- **Action:** new `CLASSES` dict in `game_state.gd` with three entries:
  - **Drifter** — balanced (1.0× across HP/STA/DMG/dodge_iframes), the default
  - **Vanguard** — 1.25× HP, 0.80× STA, 1.15× DMG, 0.85× dodge i-frames (heavy melee)
  - **Nimble** — 0.75× HP, 1.25× STA, 0.90× DMG, 1.60× dodge i-frames (fragile but evasive)
- New `class_id` field, `class_changed(id)` signal, `set_class(id)` setter (no-op for invalid/unchanged), and four mult helpers. Persisted to `user://save.cfg` under `cosmetic/class_id`. `reset_progress()` resets to "drifter" and emits the signal.
- `Player._ready` multiplies MAX_HP by `class_hp_mult()` (after the rune-bought additive bonus so the math chains right) and MAX_STAMINA by `class_sta_mult()`.
- `_tick_dodge` multiplies the iframe_window by `class_dodge_iframe_mult()` on TOP of `veil_iframe_mult` — Aether Veil + Nimble = 3.2× i-frame duration.
- `combat_manager` multiplies damage by `class_dmg_mult()` alongside the existing wrath/heavy/combo math.
- New MainMenu Class row: 3 buttons (Drifter/Vanguard/Nimble) under the existing Outfits row, plus a description label that updates live. Same toggle-tint pattern as outfits.
- HUD loadout label now reads `<difficulty> · <outfit> · <class>` so the player can verify their class mid-run.
- **Why:** the existing upgrade tree pushed everyone toward the same kit. Classes give the player a *strategic* knob upfront — pick one before queuing a map and the run feels different — without making the upgrade system meaningless (rune bonuses still stack on top).
- **Files:** `scripts/game_state.gd` (CLASSES dict + class_id + signal + helpers + setter + save/load + reset), `scripts/player_controller.gd` (apply hp/sta/iframe mults), `scripts/combat_manager.gd` (apply dmg mult), `scenes/MainMenu.tscn` (Class row + description), `scripts/main_menu.gd` (wire + refresh), `scripts/hud.gd` (loadout label).

## 2026-05-10 — loop iter 27 — lobber, storm, tempest

### LOG-0127 [loop27/scene] Tempest.tscn — storm + lobber arena (28th map)

- **Action:** 36 m dark stone disc with 4 black 2×7×2 pillars at offset positions (±7, ±7) for cover, cool central OmniLight (color `(0.55, 0.78, 1.20)`, energy 1.4), deep blue stormy sky + indigo fog. A `StormZone` Node3D at center handles periodic strikes (interval 4.6 s, radius 15, damage 22, bolt_radius 2.4, telegraph 1.10 s). Spawns 3 Yaku at the inner ring (HP 75, DMG 16, speed 3.0) + 2 Lobbers at NE/SW corners (HP 75, DMG 14, lob telegraph 1.20 s, AOE 2.5 m). Tier `expert` (1.15×/1.10×/1.30×). Speedrun target 90 s.
- **Why:** combines two NEW threat types in one map so the player learns both via cross-pressure — pillars block lobs but expose you to storm strikes; standing in the open dodges lobs but bolts find you. The bolt and lob telegraphs use distinct colors (cyan vs amber) so the player can prioritize at a glance.
- **Files:** new `scenes/Tempest.tscn`, `scenes/MainMenu.tscn` button, `scripts/main_menu.gd` wire, `scripts/achievements_panel.gd` roster, `scripts/game_state.gd` SPEEDRUN_TARGETS (90 s) + ARENA_MODS, `tests/test_citadel_loads.gd`.

### LOG-0126 [loop27/system] StormZone hazard

- **Action:** new `scripts/storm_zone.gd` — Node3D that ticks `strike_interval` (default 4.5 s) and on each tick picks a random point inside a `radius` disc using `(angle, sqrt(uniform) * radius)` for area-uniform sampling. Spawns a cyan ground disc + tall thin column telegraph (1.10 s windup, both grow toward full size with QUAD ease), then on timeout flashes white, fades both meshes, and runs a damage check on any player inside `bolt_radius`. Skips entirely while no player exists or the player is outside `radius * 1.4` so empty arenas don't churn. Damage is configurable (default 22) and uses `heavy_hit` SFX with 0.10 pitch jitter.
- **Why:** wanted a passive, position-pressure hazard that punishes "stand still and trade" play even when no enemy is near, similar to safezone-style mechanics. The disc + column dual-telegraph means it reads in a glance from any camera angle (top-down sees the disc, low-angle sees the column).
- **Files:** new `scripts/storm_zone.gd`.

### LOG-0125 [loop27/enemy] Lobber zombie variant (telegraphed AOE)

- **Action:** new `scripts/lobber_zombie.gd` extends RangedZombie. Override `_fire_at`:
  1. Snaps strike point to player's CURRENT ground position (no leading)
  2. Calls `_spawn_telegraph(strike)` — amber disc on the ground (color from `gs.telegraph_color()` so colorblind palette is honored), scales `0.05 → 1.0` over 1.20 s with QUAD ease
  3. Calls `_spawn_lob_visual(muzzle, strike)` — small glowing orange puck arcs through the air via parallel x/z linear + y parabolic tweens, lasting the same 1.20 s, then frees
  4. After windup: `_resolve_strike(center)` — if player within 2.5 m radius, deal `projectile_damage`, spawn HitSpark; flash disc white + fade
- New `scenes/Lobber.tscn` mirrors RangedZombie.tscn structure, in groups `["zombie", "ranged_zombie", "lobber"]`. Default fire_interval bumped to 2.4 s and aggro_range to 26 m so they sit further back than vanilla turrets.
- **Why:** straight-line projectiles are easy to dodge by strafing; lobbers force the player to MOVE away from a fixed point. Combined with melee enemies they create a "where do I stand" puzzle that the existing roster lacked.
- **Files:** new `scripts/lobber_zombie.gd`, new `scenes/Lobber.tscn`.

## 2026-05-10 — loop iter 26 — slip system, glacier, slow-mo kill, badges

### LOG-0124 [loop26/scene] Glacier.tscn — low-friction ice arena (27th map)

- **Action:** 40 m pale floor with 2 small obsidian-gold safe pads at NW + SE corners (4.5×4.5, raised 0.18 m), 4 ice pillars at the cardinal (1.4×5×1.4 boxes 8 m out from center), bright cool OmniLight at center (color `(0.85, 0.92, 1.10)`, energy 1.6), pale frost sky + thick blue-white fog. The whole 38×38 floor is wrapped in a single SlipZone Area3D (intensity 0.82) so the player glides — the safe pads are NOT covered. Spawns 4 Yaku at the cardinal markers + 2 ranged Skeletonzombies at NE + SW corners (kept on safe pads to stay accurate). Tier `veteran` (1.10×/1.05×/1.20×). Speedrun target 75 s.
- **Why:** the slip mechanic is its own movement-skill puzzle that teaches the player to start their dodge BEFORE they think they need it. Pairing it with ranged enemies forces them to reach the shooters across slippery ground rather than running them down with normal speed.
- **Files:** new `scenes/Glacier.tscn`, new `scripts/slip_zone.gd`, `scripts/player_controller.gd` (slip_intensity field + accel/decel branch), `scenes/MainMenu.tscn` button, `scripts/main_menu.gd` wire, `scripts/achievements_panel.gd` roster, `scripts/game_state.gd` SPEEDRUN_TARGETS (75 s) + ARENA_MODS, `tests/test_citadel_loads.gd`.

### LOG-0123 [loop26/system] Slip-zone movement system

- **Action:** new `slip_intensity: float` on Player (0 = normal, 1 = pure ice). When > 0:
  - Direct velocity-set is replaced by `move_toward(velocity.x, target_x, accel * delta)` where accel is `lerp(40, 5, slip_intensity)` — full ice gives ~5 m/s² accel
  - Decel step shrinks to `SPEED_WALK * lerp(1.0, 0.18, slip_intensity)` so releasing input means a long glide
  - Body turn rate scales by `lerp(1.0, 0.45, slip_intensity)` so spinning doesn't escape the inertia
- New `slip_zone.gd` Area3D script bumps the player's slip_intensity on enter (using `max()` so a stronger zone wins) and clears to 0 on exit. Scenes drop a SlipZone wherever they want frictionless ground.
- **Why:** wanted a movement variation that adds skill expression without changing the combat loop. Ice arenas in souls-likes (Frostbite Sanctum etc.) work because they reward planning and reading; the per-zone intensity knob also leaves room for partial-friction zones later (snow at 0.4, oil at 1.0).
- **Files:** `scripts/player_controller.gd`, new `scripts/slip_zone.gd`.

### LOG-0122 [loop26/feel] Boss death slow-mo + zoom

- **Action:** when `_on_boss_died` fires, drop `Engine.time_scale` to 0.35 for 1.0 wall-clock second (real-time `SceneTree.create_timer(1.0, true, false, true)` so slow-mo doesn't drag the recovery), tween the player's Camera3D fov from base → max(40, base−18) over 0.18 s, hold 0.45 s, then back to base over 0.55 s. Boss roar SFX kicks at the same moment. Camera search recurses through the CameraRig hierarchy via new `_find_camera3d` helper since the Camera3D may live under a Pitch/Yaw chain.
- **Why:** boss kills previously had a death animation but ZERO time/camera punctuation — the moment got lost in the next wave's chaos. Time hit 0.35 (not 0) so the player can still *see* the body settling, and FOV pull is short and snappy (1.18 s total) so it never feels like a cutscene.
- **Files:** `scripts/hud.gd`.

### LOG-0121 [loop26/audio,ux] Combo-chime volume slider + map-tier badges

- **Action:**
  - **Combo chime:** new `combo_chime_db` field in GameState (default −2.0, persisted to user://save.cfg under `settings/combo_chime_db`). New `set_combo_chime_db(db)` setter clamps to [−40, 6]. New ChimeRow added to SettingsMenu.tscn between Music and ColorBlind, wired in `settings_menu.gd` with `_on_chime_vol(db)` that updates GameState AND plays a one-shot pickup at the new level so the player gets a live preview while sliding. `combat_manager.gd` `pickup` chime now reads this value at hit-time.
  - **Map-tier badges:** MainMenu now appends `«novice»` / `«standard»` / `«veteran»` / `«expert»` / `«ultimate»` to each of the 26 level buttons, derived from `ARENA_MODS[path].label`. Tier color tints the button modulate too (green / grey / amber / orange / magenta). New helpers `_all_level_buttons() / _tier_word(path) / _tier_color(tier)` and a `_button_base_text` cache so the text rebuild is fully idempotent across reset, gate flips, and unlock toasts. The whole `_apply_unlock_gates` was rewritten to compute lock_reason for every button uniformly instead of branching by hardcoded scene paths.
- **Why:** combo chime had no per-effect volume — players who sprint-comboed their way through arenas reported the chimes drowning out boss audio. Map-tier badges surface the per-arena difficulty (which already affected gameplay since iter 25) directly on the button so the player can pre-read challenge level.
- **Files:** `scripts/game_state.gd` (combo_chime_db + setter + save/load), `scenes/SettingsMenu.tscn` (ChimeRow), `scripts/settings_menu.gd` (slider wire + preview), `scripts/combat_manager.gd` (read combo_chime_db at hit), `scripts/main_menu.gd` (`_all_level_buttons / _tier_word / _tier_color / _button_base_text` + rewritten `_apply_unlock_gates`).

## 2026-05-10 — loop iter 25 — boss sting, arena tiers, wrath embers, cinder

### LOG-0120 [loop25/scene] Cinder.tscn — Y-arm molten foundry (26th map)

- **Action:** 38 m obsidian disc with 3 hazard-tile arms radiating at 0°/120°/240° (3 tiles per arm, total 9), small inner ring (r=2.4), large outer ring (r=19), single bright red OmniLight at center (energy 2.8). Rust/ember sky + heavy fog (density 0.034). The arms are out-of-phase (`phase` 0.0–2.0 staggered) so the player has rolling windows when each pair clears at once. Spawns ONE Warzombie at center (HP 130, DMG 22, speed 2.6) plus 4 Yaku at the cardinal corners (HP 70, DMG 16, speed 3.4). Arena difficulty tier `expert` (1.20 HP, 1.15 DMG, 1.30 rune).
- **Why:** wanted a movement-puzzle map that uses the existing HazardTile mechanic but in a non-grid layout — the Y arms reward circling along the safe wedges instead of standing in one safe square.
- **Files:** new `scenes/Cinder.tscn`, `scenes/MainMenu.tscn` button, `scripts/main_menu.gd` wire, `scripts/achievements_panel.gd` roster, `scripts/game_state.gd` SPEEDRUN_TARGETS (80 s) + ARENA_MODS, `tests/test_citadel_loads.gd`.

### LOG-0119 [loop25/feel] Wrath trailing-ember VFX

- **Action:** in `player_controller._physics_process`, while `gs.wrath_seconds_left > 0.0` an accumulator ticks at `delta * (1 + planar_speed * 0.18)` and spawns a HitSpark at a randomized point near the player's foot (y=0.15, ±0.25 jitter) every 0.08s. Color is hot orange `Color(1.45, 0.55, 0.18)` to match the Wrath toast. Standing still drips slowly; sprinting leaves a thicker trail. Resets when Wrath expires.
- **Why:** the +35 % DMG buff was previously invisible mid-fight unless the player glanced at the relic glyph row. The trail keeps it in peripheral vision.
- **Files:** `scripts/player_controller.gd`.

### LOG-0118 [loop25/system] Per-arena difficulty modifier

- **Action:** new `ARENA_MODS` dict in `game_state.gd` mapping each scene path to `{label, hp_mult, dmg_mult, rune_mult}` across 4 tiers — *novice* (Bastion/Causeway, ~0.9×), *standard* (Crypt/Trials/Spire, 1.0×), *veteran* (Garden/Cathedral/Sanctum, 1.10×), *expert* (Abyss/Cinder, 1.20×), *ultimate* (Threshold, 1.30×). Helpers: `arena_hp_mult / arena_dmg_mult / arena_rune_mult`. `zombie._ready` multiplies HP and damage by `difficulty * arena` BEFORE snapshotting `_max_hp`. Rune payout in zombie death also stacks `arena_rune_mult` on top of `difficulty_rune_mult`. Missing scenes default to 1.0× (inert).
- **Why:** flat global difficulty made early maps feel correct on Standard but Threshold felt undersized vs. the four-warden buildup. Per-arena mod gives the world a sense of escalation without forcing the player to switch difficulty mid-run, AND raises rune payout on the harder tiers so completion rewards scale with the threat.
- **Files:** `scripts/game_state.gd`, `scripts/zombie.gd`.

### LOG-0117 [loop25/audio] Boss intro music sting

- **Action:** new `_boss_sting(1.4 s)` generator in `sfx_bank.gd` — four detuned saws at D2/A2/D3/A3 (root + fifth + octave + double-octave) with 0.18 s attack, full hold, 0.30 s release, plus a low rumble at 38 Hz to seat it. `play("boss_sting", 0.02, -2.0)` is fired from `hud._bind_boss` at the moment the boss-name banner starts to fade in. Pitch jitter is tiny (0.02) so repeated boss encounters stay recognizable. Also added a tiny `wrath_pop` noise burst (60 ms, lowpass 3.2 kHz) for future use.
- **Why:** the boss intro fade-in carries a lot of dramatic weight visually but had zero audio backing — felt anticlimactic. A sting that lasts roughly the full fade-in (~1.4 s vs the 0.45+1.6+0.5 s tween) gives the moment lift without needing any external audio asset.
- **Files:** `scripts/sfx_bank.gd`, `scripts/hud.gd`.

## 2026-05-10 — loop iter 24 — stamina vfx, relic glyphs, threshold, all-clear

### LOG-0116 [loop24/scene] Threshold.tscn — final boss arena (25th map)

- **Action:** dark 36 m disc with two concentric gold rings (inner at r=7, outer at r=18), four 9 m black pillars at the cardinal points, single huge red OmniLight (energy 3.2, range 22). The arena spawns ONE boss: HP 600 / DMG 40 / move 1.9, thicker outline 0.034 — roughly 2× the Sanctum boss. MainMenu Threshold button is `disabled` until Sanctum + Cathedral + Garden + Abyss are ALL cleared (`THRESHOLD_REQUIREMENTS` array). Locked label lists the missing wardens.
- **Files:** `scenes/Threshold.tscn`, `scenes/MainMenu.tscn`, `scripts/main_menu.gd`, `scripts/achievements_panel.gd`.

### LOG-0115 [loop24/ux] All-bosses-cleared toast

- **Action:** in `_apply_unlock_gates`, when the four Threshold prereqs are satisfied AND the special key `__threshold_unlocked` isn't already in `cleared_arenas`, set the key + save + emit a gold toast `THRESHOLD UNSEALED · all four wardens fall silent`. One-shot per save; reset_progress wipes the marker so it can fire again on a fresh run.
- **Files:** `scripts/main_menu.gd`.

### LOG-0114 [loop24/ux] Active relics HUD row

- **Action:** new `RelicGlyphs` HBoxContainer at the bottom-right of HUD. `_build_relic_row` populates 5 Labels (W S V M C — wrath/sync/veil/marrow/catalyst), each tinted to match its toast color. `_refresh_relics` runs on every relic signal: time-based ones format `"W 42s"`, the kill-counted catalyst formats `"C x3"`. Hidden when inactive so the corner stays empty during normal play.
- **Files:** `scenes/HUD.tscn`, `scripts/hud.gd`.

### LOG-0113 [loop24/feel] Stamina-exhausted VFX

- **Action:** when stamina hits 0, `hud._on_stamina_changed` flips `_exhausted = true`. `hud._process` runs a 8-Hz sin pulse: stamina bar tint lerps green↔red, and a fullscreen `ExhaustVignette` ColorRect fades from 0 to ~0.16 alpha red. Recovers (clears pulse + vignette) when stamina rises above 25%. Tells the player they're locked out of attacks/dodges without spamming a sound or text.
- **Files:** `scenes/HUD.tscn`, `scripts/hud.gd`.

### LOG-0112 [loop24/bug] `theme_font_size_override` is a Dictionary, not an int

- **Repro:** booting any scene with HUD spammed `Invalid assignment of property or key 'theme_font_size_override' with value of type 'int' on a base object of type 'Label'`. Caused 5 Labels in the new relic row to fail to size, plus several existing AchievementsPanel rows.
- **Root cause:** Godot 4 exposes `theme_font_size_override` as a Dictionary mapping override-name→int (e.g. `{"font_size": 16}`). Assigning an int directly is an "invalid assignment" — the runtime warning shipped recently looked like a hard error. Correct API is `add_theme_font_size_override("font_size", N)`.
- **Fix:** swept the codebase with grep, fixed all 5 sites in `hud.gd` + `achievements_panel.gd`.
- **Files:** `scripts/hud.gd`, `scripts/achievements_panel.gd`.

## 2026-05-10 — loop iter 23 — combo chime, catalyst, reliquary, crystal legend

### LOG-0111 [loop23/scene] Reliquary.tscn — pacifist guard puzzle (24th map)

- **Action:** dim violet shrine — circular 28 m disc with a 4 m central gold dais, four black pillars at the diagonals, soft purple ambient + omni shrine light. Spawner uses new `PacifistZombie` (4 spawn points around the central dais) — these enemies have `damage = 0` and override `_on_attack_hitbox_body_entered` to push the player via `external_velocity` (`knockback_strength=9.0` + `knockback_lift=4.0`) instead of dealing damage. Reaching the central Branch is the puzzle: you can fight back as normal (they have HP), but being shoved off the dais is the failure mode you have to manage. Portal back to Bastion is *not* gated — the map is a tactical breather, not a clear-required arena.
- **Files:** `scripts/pacifist_zombie.gd`, `scenes/{PacifistZombie,Reliquary}.tscn`, `scenes/MainMenu.tscn`, `scripts/main_menu.gd`.

### LOG-0110 [loop23/ux] Crystal variant legend in AchievementsPanel

- **Action:** added a second amber-tan legend line below the boss telegraph row: "crystal legend: GOLD AOE damage (chips player) · GREEN heal nearby · VIOLET friendly bigger AOE". Pairs with the boss telegraph legend so both color systems are documented in one glanceable place.
- **Files:** `scripts/achievements_panel.gd`.

### LOG-0109 [loop23/item] Rune Catalyst — kill-counted relic

- **Action:** trader item — 50 runes. Sets `gs.catalyst_kills_left = 5`. `Zombie._set_state(DEAD)` checks this before paying out; if charges remain, multiplies the rune award by 2.0 and decrements via `consume_catalyst_charge()`. Toast on grant + on exhaustion. First kill-counted relic (vs the time-based Wrath/Sync/Veil/Marrow), so it pairs with the boss-streak bonus very nicely on a Sanctum/Cathedral/Garden boss run.
- **Files:** `scripts/game_state.gd`, `scripts/zombie.gd`, `scripts/upgrade_menu.gd`, `scenes/UpgradeMenu.tscn`.

### LOG-0108 [loop23/audio] Combo chime + bug fix

- **Bug:** the iter-22 floating combo counter accidentally nested ALL hit feedback (resolve fill, sparks, damage numbers, hit SFX, camera shake, hit-stop) inside the `if _combo_count >= 2` guard. Result: first-swing hits silently dealt damage with zero feedback. **Fix:** moved everything except the combo Label3D back to the outer scope of `_on_body_entered`. Now first hits feel as good as combo hits again.
- **Action (combo chime):** combat_manager pitches up the `pickup` chime by `+40%` per chain step (2nd hit = 1.0×, 3rd = 1.4×) by writing `pitch_scale` directly on the most-recently-claimed SfxBank pool player after the call. Volume `-2 dB` so it sits under the hit thud. No change to SfxBank's API needed.
- **Files:** `scripts/combat_manager.gd`.

## 2026-05-10 — loop iter 22 — combo counter, conduit, marrow draught, telegraph legend

### LOG-0106 [loop22/scene] Conduit.tscn — crosswind corridor (23rd map)

- **Action:** narrow 14×60 m walled corridor with two `WindZone` Area3D zones (12 m deep) facing east at z=-14 and west at z=+14, each pushing the player at 5 m/s while overlapping. Cyan emissive floor strips visualize the wind paths. Player has to fight the push as they advance + simultaneously deal with a Yaku spawner near the wind blocks and a Survivor on the home stretch. Branch + gated portal at the south end.
- **New `wind_zone.gd`:** Area3D that on `_physics_process` adds `direction.normalized() * strength` to every overlapping player's `external_velocity`. `player_controller` zeros `external_velocity` after applying it each frame so leaving the zone immediately stops the push.
- **Files:** `scripts/wind_zone.gd`, `scenes/Conduit.tscn`, `scripts/player_controller.gd`, `scenes/MainMenu.tscn`, `scripts/main_menu.gd`.

### LOG-0105 [loop22/ux] Boss telegraph legend in AchievementsPanel

- **Action:** added a header line to AchievementsPanel above the arena list: "telegraph legend: SLAM red disc · SWEEP amber slab · CHARGE red stripe · SUMMON teal ring". Single source of truth for the boss attack vocabulary; lets a returning player remember which color = which danger.
- **Files:** `scripts/achievements_panel.gd`.

### LOG-0104 [loop22/item] Marrow Draught — stamina discount

- **Action:** trader item — 25 runes, 60 s of `MARROW_STAMINA_MULT = 0.60` on every stamina cost (attack 25 → 15, dodge 30 → 18, sprint 20/s → 12/s). `player_controller._drain_stamina` reads `gs.marrow_stamina_mult()` before subtracting. Synergy idea: stack with Wrath + Sync + Veil for an "everything on" build that's expensive but devastating.
- **Files:** `scripts/game_state.gd`, `scripts/player_controller.gd`, `scripts/upgrade_menu.gd`, `scenes/UpgradeMenu.tscn`.

### LOG-0103 [loop22/ux] Floating combo counter

- **Action:** when a swing lands and `player._combo_count >= 2`, `combat_manager` spawns a billboarded gold Label3D `xN!` above the impact point, tweens it up 1 m + fades alpha to 0 over 0.7 s, then queue_frees. Reads as a satisfying chain bonus on the 2nd / 3rd swing without competing with the floating damage number's slot.
- **Files:** `scripts/combat_manager.gd`.

## 2026-05-10 — loop iter 21 — heavy stagger, veil relic, glasshouse, enemy roster

### LOG-0102 [loop21/scene] Glasshouse.tscn — fragile floor (22nd map)

- **Action:** 24 fragile 3×3 m floor tiles in a 6×6 grid (corners gone, center clear) suspended over a void. Standing on a tile for `crack_time = 1.5 s` cracks it (visual cycle white→red, emission rises) then it tween-drops 8 m and free-frees. Vacating cools it back. The Yaku spawners keep pressure on so the player can't camp. Branch + gated portal sit on solid stone perimeter slabs at N/S edges. VoidRespawn at y=-8 catches falls.
- **Files:** `scripts/fragile_tile.gd`, `scenes/{FragileTile,Glasshouse}.tscn`, `scenes/MainMenu.tscn`, `scripts/main_menu.gd`.

### LOG-0101 [loop21/ux] Per-arena enemy roster in AchievementsPanel

- **Action:** ARENAS table now carries an `"enemies"` string per entry. A new amber-tan line `enemies: …` renders under each arena (always, not just cleared) so players can pre-read the threats before committing. Bosses called out in CAPS, special features (TURRETS, ENDLESS, etc.) flagged.
- **Files:** `scripts/achievements_panel.gd`.

### LOG-0100 [loop21/item] Aether Veil — 2x dodge i-frames

- **Action:** companion to Wrath/Sync. Trader item, 30 runes, grants 60 s where dodge i-frames double from 0.25 s → 0.50 s. GameState `veil_seconds_left` ticks down; `veil_iframe_mult()` returns 2x while active. `_tick_dodge` reads it: `iframe_window = DODGE_IFRAMES * gs.veil_iframe_mult()`. Stacks with Wrath + Sync — full trio = +35% damage, 2× resolve fill, 2× i-frames, all simultaneously.
- **Files:** `scripts/game_state.gd`, `scripts/player_controller.gd`, `scripts/upgrade_menu.gd`, `scenes/UpgradeMenu.tscn`.

### LOG-0099 [loop21/combat] Heavy-attack stagger knockback

- **Action:** `Zombie.take_damage` got two new optional args (`knockback_dir: Vector3`, `knockback_strength: float`) — applied as a velocity impulse along the attacker→target vector. Bosses resist 50% (so they don't fly across the arena). `combat_manager._on_body_entered` fills these args when the swing is heavy or fully-charged (combo_mult ≥ 1.5): heavy = 8 m/s, charged = 6+(mult-1.5)×4 m/s. Crystals + other non-Zombie bodies still use the legacy single-int signature via the `body is Zombie` check.
- **Files:** `scripts/zombie.gd`, `scripts/combat_manager.gd`.

## 2026-05-10 — loop iter 20 — perfect dodge, sync relic, steppe, cruel gate

### LOG-0098 [loop20/scene] Steppe.tscn — open horde (21st map)

- **Action:** 80×80 sun-baked plain (warm desaturated sky/fog, low ambient haze) with three big rocks for cover. Two Yaku spawners (3 markers each) plus a Zombiegirl pair = up to 8 fast-light melee attackers per wave. Player has space to kite + the live-zombie cap (14) keeps it from becoming a slideshow. 3 HealOrbs scattered for sustained engagement. Branch SW corner, gated portal NE.
- **Files:** `scenes/Steppe.tscn`, `scenes/MainMenu.tscn`, `scripts/main_menu.gd`.

### LOG-0097 [loop20/balance] Cruel difficulty unlock gate

- **Action:** SettingsMenu's Cruel button now greys + relabels "Cruel  (locked)" until `gs.is_arena_cleared("res://scenes/Sanctum.tscn")`. Clicking it while locked fires a magenta toast `CRUEL · clear the Sanctum first` instead of swapping difficulty. Refreshed every time settings open.
- **Files:** `scripts/settings_menu.gd`.

### LOG-0096 [loop20/item] Fragment of Sync — 2x Resolve relic

- **Action:** companion to Ember of Wrath. Trader item, 35 runes, grants 60 s where every landed hit fills 2 Resolve pips instead of 1. GameState `sync_seconds_left` ticks down; `sync_resolve_mult()` returns 2 while active. `player_controller.register_hit_landed` now reads it (`add = gs.sync_resolve_mult()`). Wrath + Sync stack — ember boosts damage, sync boosts heavy-attack frequency.
- **Files:** `scripts/game_state.gd`, `scripts/player_controller.gd`, `scripts/upgrade_menu.gd`, `scenes/UpgradeMenu.tscn`.

### LOG-0095 [loop20/combat] Perfect dodge → +1 Resolve

- **Action:** `player_controller.take_damage` now intercepts the `is_invincible` early-return path: if the player is BOTH invincible AND `is_dodging` (i.e. mid-dodge i-frames, not arbitrary post-state), award +1 Resolve, fire a gold spark + parry SFX, then bail before the damage applies. Souls-like reward loop — risky dodges through enemy attacks pay you back.
- **Files:** `scripts/player_controller.gd`.

## 2026-05-10 — loop iter 19 — wrath/streak hud, lunge, dodge trail, vault

### LOG-0094 [loop19/scene] Vault.tscn — 1v1 mini-boss duel (20th map)

- **Action:** circular 24 m disc with a thin gold rim torus, four tall black pillars at the cardinal points (cover for circling), strong central warm OmniLight, dense fog (0.040), almost-black sky. **Single Pumpkinhulk BossZombie at HP 380 / DMG 32 / move 1.7** with thicker outline — pure 1v1 stress test of the player's full toolkit (combo, parry, charge release, dodge i-frames). No filler enemies. Branch + gated portal at opposite edges.
- **Files:** `scenes/Vault.tscn`, `scenes/MainMenu.tscn`, `scripts/main_menu.gd`.

### LOG-0093 [loop19/feel] Dodge fire trail

- **Action:** during dodge tick, accumulates an `_dodge_trail_emitted` step counter. Every 85 ms (≈ 4 sparks across the 0.35 s dodge), spawns a HitSpark at the player's feet with a cool cyan tint `(0.55, 0.95, 1.0)` so the dodge reads as a streak even without a real dodge animation. Resets the counter when the dodge ends.
- **Files:** `scripts/player_controller.gd`.

### LOG-0092 [loop19/combat] Charge release lunge

- **Action:** when `is_charging` and `charge_factor > 1.05` on attack release, kicks `velocity` along the model's facing by `lerp(3, 7) m/s` proportional to charge fill. The heavy hit now lands in motion instead of from a static pose, and the lunge naturally extends melee reach for the player's biggest swings.
- **Files:** `scripts/player_controller.gd`.

### LOG-0091 [loop19/ux] HUD wrath timer + boss streak indicators

- **Action:** added two new bottom-right labels to HUD — `WrathLabel` shows `WRATH 42s` (warm-orange tint) while `gs.wrath_seconds_left > 0`, `StreakLabel` shows `BOSS STREAK x3` (gold) while `gs.boss_streak > 0`. Both connect to the corresponding GameState signals (`wrath_changed` ticks per-second from the autoload's `_process`, `boss_streak_changed` fires on kill / death-reset). Visibility toggles off when 0 / inactive so the corner stays clean during normal play.
- **Files:** `scenes/HUD.tscn`, `scripts/hud.gd`.

## 2026-05-10 — loop iter 18 — parry sfx, ember buff, boss streak, verdant

### LOG-0090 [loop18/scene] VerdantTrial.tscn — garden visuals + maze layout (19th map)

- **Action:** open 50×50 lawn with the warm horizon sky/fog of Garden, but with **four 14 m hedge slabs** (env_light tint) crisscrossing to force a winding path from spawn to Branch. Two corner planters with topiaries break up the open space. NavRegion bake so Yaku and Warzombie spawns path around the hedges. Branch + gated portal at opposite corners. Two HealOrbs on the central spine.
- **Files:** `scenes/VerdantTrial.tscn`, `scenes/MainMenu.tscn`, `scripts/main_menu.gd`.

### LOG-0089 [loop18/progression] Boss kill streak bonus

- **Action:** GameState `boss_streak: int` increments on each boss death (`Zombie._set_state(DEAD)` calls `register_boss_kill()`). Each boss kill at streak N pays `(1 + N × 0.25)x` runes — so streak 2 = +50%, streak 4 = +100%. Player's `take_damage` death branch calls `reset_boss_streak()`. Streak ≥ 2 fires a gold toast `BOSS STREAK xN · +X% rune bonus`.
- **Files:** `scripts/game_state.gd`, `scripts/zombie.gd`, `scripts/player_controller.gd`.

### LOG-0088 [loop18/item] Trader: Ember of Wrath

- **Action:** new consumable in UpgradeMenu — costs 40 runes, grants `WRATH_DURATION=60s` of `WRATH_DAMAGE_MULT=1.35x` damage. GameState `wrath_seconds_left: float` ticks down in `_process` (process_mode=ALWAYS so it counts during pause too — debatable, but consistent with how the player wants to read it). `combat_manager._on_body_entered` multiplies by `gs.wrath_mult()`. Trader button disables while a buff is already active to prevent stacking.
- **Files:** `scripts/game_state.gd`, `scripts/combat_manager.gd`, `scripts/upgrade_menu.gd`, `scenes/UpgradeMenu.tscn`.

### LOG-0087 [loop18/audio] Distinct parry SFX

- **Action:** new `_metallic_clang(duration, gain)` synthesizer in SfxBank — two-frequency pitch slide (1450→1180 Hz + 2350→1980 Hz) with sharp exp decay + lowpassed noise tail. Reads as a bright "ting" against the muted hit thud. Player `take_damage` mitigation branch + `Projectile` parry-deflect branch swap from "hit" → "parry". Bug fix in same file: `gs` was double-declared in `take_damage` (cinematic check + boss-streak reset both grabbed it); reused the upper one.
- **Files:** `scripts/sfx_bank.gd`, `scripts/player_controller.gd`, `scripts/projectile.gd`.

## 2026-05-10 — loop iter 17 — boss summons, hazard tiles, forge, perf cap

### LOG-0085 [loop17/scene] Forge.tscn — pulsing hazard grid (18th map)

- **Action:** dark forge floor under a strong central red OmniLight + reddish horizon. **3×3 grid of HazardTile patches** (3.5×3.5 m each) on staggered phase offsets (0.0 / 1.0 / 2.0 / 1.5 / 0.5 / 2.5 / 1.2 / 0.3 s) so the active row/column rotates predictably — the player has to read the rhythm and time their crossing. Two enemy spawns (Warzombie x2 + Yaku) corner the player into the hazard grid. Branch on the NW corner (safe), gated portal SE corner.
- **Files:** `scenes/Forge.tscn`, `scenes/MainMenu.tscn`, `scripts/main_menu.gd`.

### LOG-0084 [loop17/ux] HUD loadout corner

- **Action:** added bottom-left `LoadoutLabel` to HUD showing `Difficulty · OutfitName` (e.g. "Cruel · Crimson"). Hud._refresh_loadout() pulls from `GameState.DIFFICULTIES[id].label` and `GameState.OUTFITS[id].label` (split on the descriptor separator). Updates once on scene load.
- **Files:** `scenes/HUD.tscn`, `scripts/hud.gd`.

### LOG-0083 [loop17/perf] Live-zombie cap at 14 (excluding bosses)

- **Action:** `Zombie._ready()` first counts live non-DEAD non-boss zombies in the "zombie" group; if ≥ 14, `queue_free()` the new instance immediately before any heavy init (model load, animation map). Bosses and crystals are exempt. Defends against compounding from endless Abyss (round-scaled +1 per wave) + boss summon attack + crystal AoE cascade triggering more spawners.
- **Files:** `scripts/zombie.gd`.

### LOG-0082 [loop17/ai] Boss summon-adds — 5th attack pattern

- **Action:** boss attack rotation now also fires `_begin_summon` every 8th attack. Behavior: 1.0 s windup with a teal torus telegraph on the ground (cosmetic — non-damaging, distinct color from danger red so the player reads "back off, but not lethal"), then spawns 2 Yaku-skinned Zombie instances at ±2.4 m to the boss's sides slightly forward. Hitbox stays disabled the whole time. Uses `set_meta("_summons_done")` to ensure the spawn fires exactly once per attack cycle. New `_attack_tick` branch handles summon + charge specially, falling through to parent for basic/slam/sweep.
- **Files:** `scripts/boss_zombie.gd`.

## 2026-05-10 — loop iter 16 — crystal variants, charge cue, trader, aerie

### LOG-0080 [loop16/scene] Aerie.tscn — sky platforms with sniper towers (17th map)

- **Action:** three fixed sky pads at y=12 (west / mid / east, 16 m apart), connected by **two `OrbitPlatform` discs** (radius 4 m each, periods 7 s CCW and 6 s CW) — the player times jumps onto the orbiting bridges to cross. Two **8 m black towers** at y=12–20 flank the route with a turret RangedZombie on each (HP 70 / DMG 12) sniping across the gaps. Wide bright sky (sky_top blue, horizon golden) so the verticality reads. VoidRespawn at y=-10 returns falls to start with 16 chip damage. Branch + gated portal on the east pad.
- **Files:** `scenes/Aerie.tscn`, `scenes/MainMenu.tscn`, `scripts/main_menu.gd`.

### LOG-0079 [loop16/ux] Branch trader — one-shot consumables

- **Action:** UpgradeMenu now has a "trader" section under the upgrade buttons:
  - Full Heal — 25 runes — sets HP back to MAX
  - Full Stamina — 15 runes — sets stamina to MAX
  - Resolve Spark +1 — 12 runes — bumps Resolve by one pip
  Each spends via shared `_spend(amount)` helper that decrements `gs.runes`, emits `runes_changed`, saves. Buttons disable when unaffordable. Plays the pickup chime on success.
- **Files:** `scripts/upgrade_menu.gd`, `scenes/UpgradeMenu.tscn`.

### LOG-0078 [loop16/feel] Charge attack visual cue

- **Action:** while `is_charging`, accumulator spawns a small HitSpark at the player's chest. Cadence shrinks from 0.20 s → 0.06 s as charge fills (lerped on `(_attack_held_t - CHARGE_START) / (CHARGE_FULL - CHARGE_START)`). Color heats up too: `(1.2..1.8, 1.0..1.25, 0.45..0.75)`. Tells the player how full their charge is without an extra UI element.
- **Files:** `scripts/player_controller.gd`.

### LOG-0077 [loop16/item] Crystal variants — green heal, violet bomb

- **Action:** Crystal got `enum Variant { GOLD, GREEN, VIOLET }` + `@export var variant`. Auto-tints mesh albedo + emission via `_apply_variant_tint()`:
  - GOLD — current symmetric AoE damage (chips player, hits zombies). Spark gold.
  - GREEN — heals nearby player by `heal(35, 25)`, no damage. Spark green.
  - VIOLET — friendly AoE: 1.6× damage and 1.3× radius, but skips the player. Spark violet.
  CrystalGarden re-distributed: 4 GOLD (cover/AoE bombs), 2 GREEN (emergency heal stations), 2 VIOLET (powerful traps for groups).
- **Files:** `scripts/crystal.gd`, `scenes/CrystalGarden.tscn`.

## 2026-05-10 — loop iter 15 — chargeable attack, endless abyss, crystals, rune mult

### LOG-0076 [loop15/scene] CrystalGarden.tscn — breakable cover (16th map)

- **Action:** 48 m open arena strewn with **7 destructible gold crystals** (new `scripts/crystal.gd` + `scenes/Crystal.tscn`). Each crystal is a StaticBody3D in groups `["zombie", "crystal"]` so combat_manager's hitbox treats it as damageable, has 35 HP, and on shatter emits a 3.5 m AOE that hits **everything** including the player (60% of `burst_damage`) — turns crystals into both cover AND a tactical AoE trigger you can lure enemies into. Yaku + Survivor spawns; Branch + gated portal at opposite corners.
- **Files:** `scripts/crystal.gd`, `scenes/{Crystal,CrystalGarden}.tscn`, `scenes/MainMenu.tscn`, `scripts/main_menu.gd`.

### LOG-0075 [loop15/balance] Difficulty rune multiplier

- **Action:** DIFFICULTIES table got a third column `rune_mult` (0.70 / 1.00 / 1.60). New `GameState.difficulty_rune_mult()`. `Zombie._set_state(DEAD)` multiplies its base award by it before calling `add_runes` — Cruel pays out 1.6× per kill, Easy 0.7×.
- **Files:** `scripts/game_state.gd`, `scripts/zombie.gd`.

### LOG-0074 [loop15/mode] Endless Abyss — wave loop with scaling

- **Action:** WaveDirector got `endless: bool` export. After boss death, instead of stopping, increment `_round`, reset `_wave_idx = 0`, restart waves with `hp×1.4^(round-1)`, `dmg×1.2^(round-1)` and one extra zombie per wave each round. New toast prefixes `ROUND N · WAVE M / K`. GameState gained `max_rounds: Dictionary[scene_path → int]` + `record_round(scene, round)` which writes a high-water mark and emits `NEW HIGH ROUND` toast on improvement. Abyss scene flips `endless = true`. Round persists across sessions.
- **Files:** `scripts/wave_director.gd`, `scripts/game_state.gd`, `scenes/Abyss.tscn`.

### LOG-0073 [loop15/combat] Chargeable heavy attack

- **Action:** `attack` (LMB) is now both tap and hold. Tap (< 0.20 s) → instant normal/combo swing. Hold ≥ 0.20 s → enters charge; release fires a heavy single hit with damage scaled `1.0 → 2.0` linearly between 0.20 s and 0.85 s of hold. Charged release breaks combo (can't double-stack with chain). Stamina cost: +12 on a charged release. Implemented as `_attack_held` + `_attack_held_t` tracker; press just records intent, release fires.
- **Caveat:** introduces a 0.20 s perceived input lag on every attack — short enough most players won't notice but visible if you're looking for it.
- **Files:** `scripts/player_controller.gd`.

## 2026-05-10 — loop iter 14 — parry, charge dash, lift spiral, leaderboards

### LOG-0071 [loop14/scene] LiftSpiral.tscn — orbiting platforms (15th map)

- **Action:** central 14 m black spire with a static gold start pad on the side and a static gold top pad above. Three `OrbitPlatform` discs (new `scripts/orbit_platform.gd`) sweep in horizontal circles around the spire at radius 5 m, periods 7.0 / 6.0 / 5.5 s, alternating CCW/CW. Player times jumps from start → A → B → C → top. VoidRespawn under everything respawns to start with 12 chip damage on a fall. One Yaku roams the start pad. The non-gated portal at the top makes this a pure platforming challenge — the speedrun reward (target 55 s) is the gameplay incentive instead of zombie clearing.
- **Files:** `scripts/orbit_platform.gd`, `scenes/LiftSpiral.tscn`, `scenes/MainMenu.tscn`, `scripts/main_menu.gd`.

### LOG-0070 [loop14/ui] Top-5 leaderboard per arena

- **Action:** GameState got `leaderboards: Dictionary[scene_path → Array[float]]` (sorted ascending, capped at 5). Every `record_clear_time` now appends + sorts + truncates. `AchievementsPanel` renders an extra cyan line under each cleared arena: `top times: 1. 00:23.45   2. 00:24.10   …`.
- **Files:** `scripts/game_state.gd`, `scripts/achievements_panel.gd`.

### LOG-0069 [loop14/ai] Boss charge dash — 4th attack pattern

- **Action:** boss attack rotation expanded to basic → basic → slam → sweep → basic → charge → repeat. New `_begin_charge` + override of `_attack_tick` for charge kind: faces player during 0.65 s windup (drawing a long forward red stripe via `_spawn_charge_telegraph`), then dashes forward at 14 m/s for 0.45 s with a small forward hitbox (1.6×1.6×2.0). Damage 1.3× base. Recovery deceleration 22 m/s² so the boss doesn't slide forever.
- **Files:** `scripts/boss_zombie.gd`.

### LOG-0068 [loop14/combat] Player parry — hold heavy_attack to deflect

- **Action:** repurposed the unused `heavy_attack` (RMB / RT) action as a *hold-to-parry* stance. While held + grounded + not attacking + stamina > 0: drains 18 stamina/s, sets `is_parrying = true`, model_container leans back 0.18 rad. `take_damage` multiplies incoming damage by 0.30 when parrying and pings a gold spark. `Projectile._on_body_entered` now checks the `is_parrying` flag — if true, reverses velocity, swaps collision_mask from player layer to zombie layer, and re-aims the visual via `look_at` so the deflected shot can hit the original turret.
- **Files:** `scripts/player_controller.gd`, `scripts/projectile.gd`.

## 2026-05-10 — loop iter 13 — turret enemies, boss sweep, foundry, colorblind

### LOG-0067 [loop13/scene] Foundry.tscn — vertical industrial (14th map)

- **Action:** dark forge floor lit by a strong central warm OmniLight, two black 7 m pillars supporting two long catwalks at y=6. Two 25° ramps connect ground to catwalks. **Two ranged turret zombies** (Skeletonzombie skin + RangedZombie script) sit on each catwalk and snipe; **two Warzombies** patrol the floor — the player has to either close the gap or kite around the pillars to break line of sight. Branch + gated portal at the SW corner.
- **Files:** `scenes/Foundry.tscn`, `scenes/MainMenu.tscn`, `scripts/main_menu.gd`.

### LOG-0066 [loop13/a11y] Color-blind palette toggle

- **Action:** GameState got `colorblind_mode: bool` plus `danger_color()` (player-hit sparks) and `telegraph_color()` (boss slam discs). On = swap red→magenta, swap red telegraph→amber-yellow. Both are still distinguishable from the gold/blue identity colors. Settings panel got a CheckButton row "Color-blind palette". player_controller's hurt spark and boss_zombie's slam disc material both pull through the helpers.
- **Files:** `scripts/game_state.gd`, `scripts/player_controller.gd`, `scripts/boss_zombie.gd`, `scenes/SettingsMenu.tscn`, `scripts/settings_menu.gd`.

### LOG-0065 [loop13/ai] Boss sweep attack — 3rd pattern

- **Action:** BossZombie attack rotation now goes basic → basic → slam → sweep → repeat. Sweep characteristics: 0.55 s windup (faster than slam's 1.2 s), 0.22 s active, 5×1.4×6 forward box hitbox positioned 2 m in front of the boss, 1.35× damage. New `_spawn_sweep_telegraph()` draws a flat amber rectangular slab via PlaneMesh that scales from 10 % to full size during the windup — distinct shape from the slam disc so the player can read the difference in a glance.
- **Files:** `scripts/boss_zombie.gd`.

### LOG-0064 [loop13/ai] Ranged turret zombie + Projectile

- **Action:** new `Projectile` Area3D (slow-moving emissive sphere with a point light, masks player layer, deals fixed damage on overlap, auto-frees after 3.5 s lifetime). New `RangedZombie` extends `Zombie`, sets `move_speed = 0`, overrides `_chase_tick` to face the player and fire a Projectile every `fire_interval = 1.6 s`. Also overrides `_attack_tick` to never enter melee. `Zombie._chase_tick`'s pathing is bypassed cleanly so turret zombies stay rooted and snipe.
- **Files:** `scripts/projectile.gd`, `scenes/Projectile.tscn`, `scripts/ranged_zombie.gd`, `scenes/RangedZombie.tscn`.

## 2026-05-10 — loop iter 12 — navmesh, dodge roll, garden trials, gamepad

### LOG-0063 [loop12/scene] GardenTrials.tscn — open + waves (13th map)

- **Action:** 48×48 lawn under a warm horizon sky with a central gold dais + accent torus. New `WaveDirector` config: 3 progressive waves (5 Zombiegirls → 4 Survivors → 3 Warzombies) followed by a Skeletonzombie BossZombie (HP 240, fast 3.4 m/s — combines Garden's open feel with Abyss's wave pacing). Branch on the western edge, gated portal east. The `(Open + waves)` MainMenu entry tags this as a hybrid.
- **Files:** `scenes/GardenTrials.tscn`, `scenes/MainMenu.tscn`, `scripts/main_menu.gd`, `tests/test_citadel_loads.gd`.

### LOG-0062 [loop12/input] Controller / gamepad bindings

- **Action:** appended `InputEventJoypadMotion` axes 0/1 to move actions and `InputEventJoypadButton` indices to all combat actions in `project.godot`:
  - L stick → move; R stick → camera (polled in camera_rig._process)
  - A (0) jump · B (1) dodge · X (2) attack · Y (3) interact
  - LB (4) lock-on · RB (5) sprint hold · RT (7) heavy attack
  Camera rig polls `Input.get_joy_axis(0, JOY_AXIS_RIGHT_X / JOY_AXIS_RIGHT_Y)` each frame with a 0.18 dead zone and 2.6 rad/s base sensitivity (multiplied by GameState.mouse_sens_mult). Skipped while paused so menus stay responsive.
- **Files:** `game/project.godot`, `scripts/camera_rig.gd`.

### LOG-0061 [loop12/feel] Procedural dodge roll (replaces jump-anim placeholder)

- **Action:** dropped `data_loader.play_role("jump")` from `_start_dodge`. Instead, snap-face model_container yaw to the dodge direction (otherwise the lerp catches up too late and the roll reads as a slide), then tween `model_container.rotation:x` from 0 to -TAU over `DODGE_DURATION` with quad-in-out easing. The yaw lerp only writes `rotation:y`, so the roll doesn't fight the facing logic. Final callback snaps `rotation.x` back to 0 in case the tween rounds short.
- **Files:** `scripts/player_controller.gd`.

### LOG-0060 [loop12/ai] Runtime NavigationRegion3D bake — Maze, Crypt, Cathedral

- **Action:** `scripts/nav_baker.gd` extends NavigationRegion3D, builds a NavigationMesh (cell_size 0.25 to match the default map), parses geometry from static colliders on the world layer, and `bake_navigation_mesh()` after a one-frame defer so spawners settle. Added a `<NavRegion>` child to Maze, Crypt, and Cathedral. Existing `Zombie._chase_tick` already calls `nav.target_position = player_pos` and `nav.get_next_path_position()` — those queries now return real waypoints around walls instead of identity-fallback to direct vector. (Bumped cell_size from 0.30 to 0.25 to silence the `cell_size mismatch` engine warning when joining the default navigation map.)
- **Files:** `scripts/nav_baker.gd`, `scenes/{Maze,Crypt,Cathedral}.tscn`.

## 2026-05-10 — loop iter 11 — objectives, footsteps, maze, achievements

### LOG-0059 [loop11/scene] Maze.tscn — corridor stalker map (12th map)

- **Action:** 44×44 dark stone floor with four 20 m wall slabs forming overlapping corridors that block direct line of sight from the player's spawn to the Branch (opposite corner). Two warm Omni lamps mark the spawn and the goal. New Skeletonzombie + Parasite spawns scattered along the corridor pinch points so they ambush as you turn each blind corner. Branch + gated portal at the opposite corner. (Zombies path direct-vector — they bonk into walls but lurk at chokepoints, which fits the maze theme. Future: bake a NavigationRegion3D so they truly path around.)
- **Files:** `scenes/Maze.tscn`, `scenes/MainMenu.tscn`, `scripts/main_menu.gd`.

### LOG-0058 [loop11/ux] Achievements panel

- **Action:** `scenes/AchievementsPanel.tscn` + `scripts/achievements_panel.gd`. Reachable from MainMenu footer ("Achievements" button). Lists every arena (12 entries) with three glyphs — cleared / flawless / speedrun — plus the player's best time and the speedrun target. Greyed for not-yet-cleared entries, gold-tinted body for cleared ones. Read-only, opens with Esc-to-close.
- **Files:** `scripts/achievements_panel.gd`, `scenes/AchievementsPanel.tscn`, `scenes/MainMenu.tscn`, `scripts/main_menu.gd`.

### LOG-0057 [loop11/audio] Footstep SFX

- **Action:** `_noise_burst(0.07, 6.0, 0.5, 1200)` added to SfxBank as `step` — short low-passed thud (1.2 kHz cutoff). player_controller plays one every 0.36 s while sprinting / 0.52 s while walking, only when on the floor + planar speed > 0.5 + not attacking. Accumulator resets on airborne so stops are clean.
- **Files:** `scripts/sfx_bank.gd`, `scripts/player_controller.gd`.

### LOG-0056 [loop11/progression] Per-arena Flawless + Speedrun bonuses

- **Action:** GameState gained `arena_achievements: Dictionary` and `SPEEDRUN_TARGETS` table. `record_clear_time(scene, secs, took_damage)` now also checks: Flawless (no damage taken this run, +80 runes once); Speedrun (under per-scene target, +50 runes once). Each flag is one-shot and persisted. HUD tracks `_took_damage_this_run` by watching the player's `hp_changed` for any decreasing transition (with a baseline that absorbs first-frame snapshot so the initial "max HP" event doesn't count).
- **Files:** `scripts/game_state.gd`, `scripts/hud.gd`.

## 2026-05-10 — loop iter 10 — difficulty, unlocks, music, tide

### LOG-0055 [loop10/scene] Tide.tscn — rising-water hazard (11th map)

- **Action:** five stepping platforms at staircased heights (y=1, 2, 3, 4, 5) with a translucent blue water plane underneath. New `scripts/tide_water.gd` ping-pongs the plane between `start_y=-2.0` and `peak_y=4.7` over 38 s up / 22 s down. While the player's feet are below the water surface, ticks `take_damage(5)` every 0.7 s. Branch + gated portal at the highest pad. Two enemy spawns harass the climb.
- **Files:** `scripts/tide_water.gd`, `scenes/Tide.tscn`, `scenes/MainMenu.tscn`, `scripts/main_menu.gd`.

### LOG-0054 [loop10/audio] Procedural ambient drone

- **Action:** SfxBank gained `_drone(duration, base_hz_array, gain)` — 4 s loop built from a sum of detuned sines (110/165/220 Hz fifth+octave stack) with slow amplitude swell and per-partial vibrato. Stream uses `LOOP_FORWARD` for seamless playback. Dedicated `_music_player` plays it at GameState.music_volume_db (default -16 dB). Settings panel got a music On toggle + dB slider; both persist. SfxBank reads GameState on boot via deferred `_apply_music_state()`.
- **Files:** `scripts/sfx_bank.gd`, `scripts/game_state.gd`, `scripts/settings_menu.gd`, `scenes/SettingsMenu.tscn`.

### LOG-0053 [loop10/ux] MainMenu unlock gating

- **Action:** `UNLOCK_REQUIREMENTS` table maps each gated arena to the prerequisite scene path (Sanctum→Citadel, Cathedral→Causeway, Spire→Cathedral, Abyss→Crypt). `_apply_unlock_gates()` runs on _ready and on `upgrades_changed`, disables the corresponding Button + greys it + appends "  ·  locked (clear X)" to the label. Idempotent via prefix-split so repeated refreshes don't keep stacking the suffix.
- **Files:** `scripts/main_menu.gd`.

### LOG-0052 [loop10/balance] Difficulty modes

- **Action:** GameState `difficulty_id` + DIFFICULTIES table — `easy` (HP×0.7, DMG×0.75), `standard` (×1.0/×1.0), `cruel` (HP×1.4, DMG×1.3). Settings panel got a 3-button row that sets it via `set_difficulty()`. `Zombie._ready` applies the multiplier to `hp` and `damage` BEFORE snapshotting `_max_hp` so the boss bar and damage flow scale correctly. Selecting a difficulty fires a toast.
- **Files:** `scripts/game_state.gd`, `scripts/zombie.gd`, `scenes/SettingsMenu.tscn`, `scripts/settings_menu.gd`.

### LOG-0051 [loop10/bug] main_menu.gd — Edit-collapsed function bodies + bad Callable.unbind(0)

- **Repro:** editor scan → `Parse Error: There is already a variable named "gs" declared in this scope.` plus runtime `Amount of unbind() arguments must be 1 or greater.`
- **Root cause:** my Edit that added `_apply_unlock_gates` accidentally inserted its body inline at the tail of `_ready()`, leaving two `var gs` declarations in the same scope. Separately, `gs.connect("upgrades_changed", _refresh_runes.bind(0))` was wrong — `upgrades_changed` carries 0 args, and `unbind(0)` is invalid (must be ≥1).
- **Fix:** moved the function out and just connect the methods directly (their default args handle the no-arg signal).
- **Files:** `scripts/main_menu.gd`.

## 2026-05-10 — loop iter 9 — audio, settings, mini-map, abyss

### LOG-0050 [loop9/scene] Abyss.tscn — wave-based arena (10th map)

- **Action:** circular 32 m red-lit arena (two warm OmniLights at the poles, sky tinted blood-orange). New `WaveDirector` Node3D drives spawning: 3 progressive waves (4 Zombiegirls → 5 Yakus → 4 Warzombies, each tougher than the last) followed by a Pumpkinhulk BossZombie. Polls every 0.6 s for live zombies; on empty after a wave, waits `inter_wave_delay=2.5 s`, runs the next. After the final wave triggers the boss; on boss death emits "ABYSS CLEARED" toast. Branch + gated portal at the sides.
- **Files:** `scripts/wave_director.gd`, `scenes/Abyss.tscn`, `scenes/MainMenu.tscn`, `scripts/main_menu.gd`.

### LOG-0049 [loop9/ux] Mini-map overlay

- **Action:** `scripts/minimap.gd` — pure `_draw` Control rendered top-left in HUD. Per frame: queue_redraw(), then draws background disc + ring, projects every node in groups `zombie / branch / portal` from world XZ to local 2D centered on the player, with `world_units_per_pixel=0.32`. Bosses are drawn larger + more saturated. Player marker is a gold circle with a 12 px line indicating camera_rig yaw direction. Out-of-radar nodes are clipped.
- **Files:** `scripts/minimap.gd`, `scenes/HUD.tscn`.

### LOG-0048 [loop9/ux] Settings menu

- **Action:** `scenes/SettingsMenu.tscn` + `scripts/settings_menu.gd` — overlay reachable from MainMenu's footer. Two HSliders: mouse sensitivity (0.2x – 3.0x, step 0.05) and master volume (-40 dB to +6 dB, step 0.5). Both persist via GameState (`mouse_sens_mult`, `master_volume_db`). camera_rig multiplies its raw MOUSE_SENS by `gs.mouse_sens_mult` per event. Master volume routes to `AudioServer.set_bus_volume_db(0, db)`. "Test Sound" button plays the pickup chime so the player can hear the volume change.
- **Files:** `scripts/settings_menu.gd`, `scenes/SettingsMenu.tscn`, `scripts/game_state.gd`, `scripts/camera_rig.gd`, `scenes/MainMenu.tscn`, `scripts/main_menu.gd`.

### LOG-0047 [loop9/audio] SfxBank — procedural audio (no shipped assets)

- **Action:** `scripts/sfx_bank.gd` autoload. Builds 10 `AudioStreamWAV` samples in code at boot — pure GDScript synthesis, no audio files needed:
  - `hit / heavy_hit` — exp-decayed noise burst, optional 1-pole lowpass
  - `hurt / jump / rest / death` — sine pitch sweeps (down for hurt/death, up for jump)
  - `pickup / portal` — sequential sine arpeggios (3- and 4-note chimes)
  - `dodge` — soft bandlimited noise whoosh
  - `boss_roar` — vibrato-modulated descending sine
  Uses an 8-player round-robin AudioStreamPlayer pool with ±6% pitch jitter so successive triggers don't sound identical. Wired into player_controller (jump/dodge/hurt/death), combat_manager (hit/heavy), heal_orb (pickup), branch (rest), portal (portal), boss_zombie (roar on phase 2).
- **Files:** `scripts/sfx_bank.gd`, `project.godot` (autoload), `scripts/{player_controller,combat_manager,heal_orb,branch,portal,boss_zombie}.gd`.

## 2026-05-10 — loop iter 8 — toasts, run timer, lifts, two more bosses

### LOG-0046 [loop8/scene] Spire.tscn — vertical tower with lifts (9th map)

- **Action:** three stacked floors (12 m ground, 8 m mid platform offset to +x, 8 m gold top). Two `AnimatableBody3D` lifts driven by `scripts/lift.gd` (sine-eased ping-pong tween, period 4.0/4.5 s, hold 0.6/0.7 s). LiftA goes y=0.4↔8.0, LiftB picks up from y=8.4↔16.0 — chained to climb the spire. Riding works because Godot 4 carries CharacterBody3D on AnimatableBody3D platforms. Branch on top, gated portal back to Bastion. Enemies on ground + mid landing.
- **Files:** `scripts/lift.gd`, `scenes/Spire.tscn`, `scenes/MainMenu.tscn`, `scripts/main_menu.gd`.

### LOG-0045 [loop8/ai] Garden boss + Cathedral boss — 3 distinct boss arenas

- **Action:** Garden's open layout got a Skeletonzombie BossZombie variant (HP 180 / DMG 22 / move 3.6 — fast and threatening, contrast to Sanctum's slow Pumpkinhulk and Cathedral's mid Warzombie). Now boss intro + boss bar fire across Sanctum, Cathedral, Garden — three distinct boss flavors.
- **Files:** `scenes/Garden.tscn`.

### LOG-0044 [loop8/ux] Run timer + per-arena fastest-clear

- **Action:** `hud._process` counts seconds whenever any zombie in the scene is alive. Once all zombies die for the first time, calls `GameState.record_clear_time(scene_path, seconds)`. GameState compares against `best_times[scene_path]`; if better, writes it and emits `toast("NEW BEST · scene · MM:SS.cs")` plus `best_time_updated`. HUD shows current run timer top-right; on scene load also shows the existing best below it ("BEST 01:23.45") so the player knows what to beat.
- **Files:** `scripts/hud.gd`, `scripts/game_state.gd`, `scenes/HUD.tscn`.

### LOG-0043 [loop8/ux] Toast notifications — sliding alerts

- **Action:** `GameState.toast(text, color)` signal + a `Toast` Label at top-right of HUD. Tween: alpha 0 → 1 over 0.25 s, hold 2.6 s, fade 0.5 s. Existing tween is killed on a new toast so successive triggers don't overlap. Wired in: `mark_arena_cleared` (first-time only, gold), `record_clear_time` on a new best (green). Easy to add more later.
- **Files:** `scripts/game_state.gd`, `scripts/hud.gd`, `scenes/HUD.tscn`.

### LOG-0042 [loop8/fx] HitSpark.spawn — null-parent fallback

- **Repro:** loading `Trials.tscn` via the test harness threw `Cannot call method 'add_child' on a null value at hit_spark.gd:35`. The void respawn fired `take_damage` during the test which spawned a HitSpark with `get_tree().current_scene == null` (test scenes are added under `root` directly).
- **Fix:** if the passed parent is null, fall back to `Engine.get_main_loop().root`. Cosmetic effects must never crash gameplay.
- **Files:** `scripts/hit_spark.gd`.

## 2026-05-10 — loop iter 7 — outfits, menu polish, gauntlet, second boss

### LOG-0041 [loop7/scene] Trials.tscn — "Bridge of Trials" gauntlet (8th map)

- **Action:** chain of stepping platforms zig-zagging from a large gold StartPad (z=-28) to a gold EndPad (z=+28). Six 4×4 mid-step pads alternating left/right at y=4. Below them: a 120 m kill-floor `VoidRespawn` Area3D at y=-8 that detects player and teleports back to `StartMarker` with `take_damage(14)` so falling has cost. Two enemies on platforms (Yaku x2 + Skeletonzombie) keep pressure on. Branch + portal at the EndPad. New helper script `scripts/void_respawn.gd`.
- **MainMenu:** "Bridge of Trials (Gauntlet)" button.
- **Files:** `scenes/Trials.tscn`, `scripts/void_respawn.gd`, `scenes/MainMenu.tscn`, `scripts/main_menu.gd`, `tests/test_citadel_loads.gd`.

### LOG-0040 [loop7/ai] Cathedral boss — Warzombie variant

- **Action:** Cathedral got a SpawnerCathedralBoss node pointing at `scenes/Boss.tscn` (BossZombie script) with a Warzombie FBX. HP 220 / DMG 24 / move 2.0 — tuned softer than Sanctum's Pumpkinhulk so Cathedral plays as the mid-game boss. Now both arenas trigger the boss intro cinematic + boss HP bar. Spawned at the central platform.
- **Files:** `scenes/Cathedral.tscn`.

### LOG-0039 [loop7/cosmetic] Outfit palette swap

- **Action:** `GameState` got an `outfit_id` field (`default | crimson | frost`) plus an `OUTFITS` table mapping each id to `tint / shadow / mid / lit / rim_color / rim_strength`. Persisted under `[cosmetic] outfit_id`. `data_loader._instantiate_model` now pulls `gs.get_outfit_palette()` and feeds it to `CelShadeApplier.apply` (the outline_thickness is preserved). MainMenu has a 3-button Outfits row that highlights the active selection in gold, dims the rest. Selection writes immediately and is picked up the next time the player scene loads.
- **Files:** `scripts/game_state.gd`, `scripts/data_loader.gd`, `scenes/MainMenu.tscn`, `scripts/main_menu.gd`.

### LOG-0038 [loop7/ux] MainMenu polish — runes header + Reset Progress

- **Action:** rebuilt MainMenu with a `RunesHeader` Label that shows `✦ RUNES N · HP +X DMG +Y STA +Z`, refreshing on `runes_changed` and `upgrades_changed`. Added a footer row with "Reset Progress" + "Quit". Reset is two-click armed: first click switches the button text to "Confirm Reset?" red, auto-disarms after 3 s if not pressed again. `GameState.reset_progress()` zeroes runes, all 3 upgrade levels, cleared_arenas, and outfit_id, then saves.
- **Files:** `scripts/game_state.gd`, `scripts/main_menu.gd`, `scenes/MainMenu.tscn`.

## 2026-05-10 — loop iter 6 — branch upgrades, boss phase 2, persistent clears, crypt

### LOG-0037 [loop6/scene] Crypt.tscn — narrow indoor corridors (7th map)

- **Action:** 40×40 dark stone interior with a low 4 m ceiling slab, eight thin upright wall segments arranged to create chokepoints + flanking lanes. Two warm OmniLights (gold) at N and S create dramatic pools of light through dense fog (density 0.060, the highest of any arena). Branch in the dead center. Two HealOrbs flanking. Two new enemy types: **Skeletonzombie** (HP 50, fast 3.1 m/s, hit-and-run) and **Parasite** (HP 60, slower but bigger AOE-feeling damage). Required 3 new FBX imports (Skeletonzombie / Parasite / copzombie). Portal back to Bastion is gated.
- **Files:** `scenes/Crypt.tscn`, `scenes/MainMenu.tscn`, `scripts/main_menu.gd`, `assets/zombies/{Skeletonzombie T Avelange,Parasite L Starkie,copzombie_l_actisdato}.fbx`.

### LOG-0036 [loop6/save] Persistent arena clears + permanent upgrade levels

- **Action:** GameState got `cleared_arenas: Dictionary` (used as a set) and `hp_level / dmg_level / sta_level: int`. All saved/loaded through ConfigFile sections `progress.cleared_arenas` (array of scene paths) and `upgrades.{hp,dmg,sta}_level`. Portal `requires_clear` first checks `gs.is_arena_cleared(scene_path)` — if true on entry, the gate stays open immediately (no need to re-clear after a death/restart). On `_unlock` it persists `mark_arena_cleared(scene_path)`. `player_controller._ready` reads HP/STA bonuses to recompute `MAX_HP / MAX_STAMINA` (converted from `const` to `var`). `combat_manager._on_body_entered` adds `gs.dmg_level * DMG_PER_LEVEL` to base damage.
- **Files:** `scripts/game_state.gd`, `scripts/portal.gd`, `scripts/player_controller.gd`, `scripts/combat_manager.gd`.

### LOG-0035 [loop6/ai] BossZombie phase 2 below 50% HP

- **Action:** boss connects its own `hp_changed` signal to `_check_phase`. When `current_hp <= max_hp / 2`, fires `_enter_phase_2()` once: drops slam interval from every-3rd to every-2nd attack, multiplies move_speed by 1.35, multiplies basic damage by 1.20 (also feeds the +60 % slam scalar). Spawns a hot-gold HitSpark at chest height as a no-VFX "phase shift" cue. The flag is one-shot — the boss won't bounce between phases on heal.
- **Files:** `scripts/boss_zombie.gd`.

### LOG-0034 [loop6/ux] Branch upgrade overlay — spend runes for permanent stats

- **Action:** `scenes/UpgradeMenu.tscn` (CanvasLayer in group `upgrade_menu`) + `scripts/upgrade_menu.gd`. Three buttons: +25 MAX HP / +6 ATTACK DMG / +20 MAX STAMINA, each costing `30 + level * 25` runes (so first 3 buys = 30, 55, 80). Disabled state when unaffordable. Branch.gd's `_rest()` now `call_deferred("_open_upgrade_menu")` which scans the group and opens the first instance. Menu pauses the tree, captures upgrade purchases, hot-applies HP/STA caps to the live player so the bar grows immediately. Closes on E / Esc. Instanced into all 7 gameplay scenes.
- **Files:** `scripts/upgrade_menu.gd`, `scenes/UpgradeMenu.tscn`, `scripts/branch.gd`, `scripts/game_state.gd`, `scenes/{Main,Causeway,Citadel,Sanctum,Cathedral,Garden,Crypt}.tscn`.

## 2026-05-10 — loop iter 5 — combo, runes, boss intro, garden

### LOG-0033 [loop5/scene] Garden.tscn — open outdoor arena (6th map)

- **Action:** large 60×60 lawn with warm horizon sky, light fog. Four low waist-high white walls scattered for cover, four corner planters with gold rims + dark sphere topiaries. Two Branches (BranchN, BranchS) at opposite ends — first time the player can rest at either pole. Three HealOrbs scattered. Wider zombie mix: Zombiegirl + Yaku + Survivor + Warzombie (mid-game tank). Single PortalToBastion at the west edge.
- **MainMenu:** new "Garden (Open)" entry — 6th destination button.
- **Files:** `scenes/Garden.tscn`, `scenes/MainMenu.tscn`, `scripts/main_menu.gd`, `tests/test_citadel_loads.gd`.

### LOG-0032 [loop5/cinematic] Boss intro — 2.5s freeze + name banner

- **Action:** added `cinematic_active: bool` to GameState. `player_controller._physics_process` early-returns gravity-only when the flag is true (animation forced to "idle"). `hud._bind_boss` now precedes the HP-bar fade-in with: set flag → fade in centered Label "PUMPKINHULK L SHAW" at font_size 56 over 0.45 s → hold 1.6 s → fade out 0.5 s → clear flag → fade in HP bar.
- **Files:** `scripts/game_state.gd`, `scripts/player_controller.gd`, `scripts/hud.gd`, `scenes/HUD.tscn`.

### LOG-0031 [loop5/save] Rune currency + ConfigFile autoload

- **Action:** new `scripts/game_state.gd`, registered as autoload `GameState` in `project.godot`. Tracks `runes: int` and a `cinematic_active: bool` flag. Exposes `add_runes(n)`, `reset_runes()`, `runes_changed` signal. Persists to `user://save.cfg` (ConfigFile) on every change; loads on `_ready`. `Zombie._set_state(DEAD)` awards `max(4, _max_hp/6)` runes per kill, ×5 multiplier on `boss` group nodes. HUD got a top-right "✦ RUNES N" label that listens for `runes_changed`.
- **Files:** `scripts/game_state.gd`, `scripts/zombie.gd`, `scripts/hud.gd`, `scenes/HUD.tscn`, `project.godot`.

### LOG-0030 [loop5/combat] Combo: chain attacks within 0.45s

- **Action:** player tracks `_combo_window` + `_combo_count`. When a swing's `is_attacking` flips false, the window opens for `COMBO_WINDOW=0.45` s. Re-pressing `attack` inside it skips the stamina cost and increments the chain (cap 3). `combat_manager.start_attack()` got a `combo_mult` arg (1.0 → 1.18 → 1.36) that scales final damage. Heavy attack (Resolve consumed) is mutually exclusive with combo so the player can't double-dip on the buff stack.
- **Files:** `scripts/player_controller.gd`, `scripts/combat_manager.gd`.

## 2026-05-10 — loop iter 4 — boss bar, gated portals, tower, tutorial

### LOG-0029 [loop4/scene] Cathedral.tscn — vertical 3-tier tower

- **Action:** built `scenes/Cathedral.tscn` — three stacked cylinder discs (ground 16 m, mid 8 m at y=5, top 5 m at y=10), connected by two zig-zag ramps. Four 14 m black pillars with gold caps frame the tower at the cardinal points. Branch sits on the top tier (y=12.45) — sanctuary above the fight. Enemy mix: Zombiegirl + Yaku on ground, Survivor on the mid landing. HealOrbs at one ground corner and on the mid platform. Portal back to Bastion is on the ground floor with `requires_clear=true` (locked until you purify the cathedral).
- **MainMenu:** new "Cathedral (Tower)" entry. Bastion got a `PortalToCathedral` next to its existing two portals.
- **Files:** `scenes/Cathedral.tscn`, `scenes/MainMenu.tscn`, `scenes/Main.tscn`, `scripts/main_menu.gd`, `tests/test_citadel_loads.gd`.

### LOG-0028 [loop4/ux] Tutorial overlay — fades in for first 6s

- **Action:** added `TutorialPanel` to `HUD.tscn` — bottom-center single-line label listing every binding (WASD / Mouse / Shift / Space / LMB / RMB / Ctrl / Tab / E / Esc). `hud.gd._ready()` schedules a 6 s fade-out via tween, AND `hud._input()` early-dismisses on the first input event so a player who already knows the controls isn't blocked by it. Modulate alpha-tween 1 → 0 over 0.6 s, then `visible = false`.
- **Files:** `scenes/HUD.tscn`, `scripts/hud.gd`.

### LOG-0027 [loop4/portal] Level-cleared gate

- **Action:** `Portal` got `requires_clear: bool` + `locked_text: String` exports. When true, the portal starts dimmed (low-emission grey ring/disc, 0.4 light energy) and won't react to `interact` even with the player inside. A 0.5 s polling Timer counts non-DEAD `Zombie` group members; once the count hits 0, `_unlock()` restores the cached gold colors + light energy and the prompt switches from `locked_text` to `prompt_text`. Applied to: `Citadel.PortalToSanctum` ("SEALED · cleanse the Citadel first"), `Sanctum.PortalToCitadel` ("SEALED · slay the Warden"), `Cathedral.PortalToBastion` ("SEALED · purify the Cathedral").
- **Files:** `scripts/portal.gd`, `scenes/{Citadel,Sanctum,Cathedral}.tscn`.

### LOG-0026 [loop4/hud] Boss HP bar + name plate

- **Action:** `Zombie` got a new `hp_changed(hp, max_hp)` signal + a `_max_hp` snapshot captured in `_ready` (so it survives subsequent `take_damage` decrements). HUD got a `BossPanel` Control at top-center with a `Label` (boss name) and a `ProgressBar` (red `1, 0.4, 0.35` modulate). On `_ready` the HUD waits two process frames (so deferred boss spawn lands), scans `get_tree().get_nodes_in_group("boss")`, connects to the first match's `hp_changed` and `died`, and fades the panel in over 0.5 s. On boss death: fade out and free the binding. Boss name pulls the FBX file stem (e.g. `Pumpkinhulk L Shaw · Warden of the Sanctum`).
- **Files:** `scripts/zombie.gd`, `scripts/hud.gd`, `scenes/HUD.tscn`.

## 2026-05-10 — loop iter 3 — pickups, real boss, fourth map

### LOG-0025 [loop3/scene] Causeway.tscn — bridge corridor (4th map)

- **Action:** elevated 5 m × 56 m white-bone bridge floating above a black void slab. Dark sci-fi sky with warm horizon, cool fog (density 0.022). Six gold lamp posts (cylinder bases + omni warm lights) on each rail at 22 m intervals. Branch sits midway. Two HealOrbs flanking the Branch. **Two portals** at the ends — one back to Bastion, one forward to Citadel — making this a true traversal scene. Two enemy spawns: Yaku (fast, light) at the ends, Survivor near the middle.
- **Hooks:** Bastion now has a `PortalToCauseway` next to its existing `PortalToCitadel`. MainMenu got a "Causeway (Bridge)" button.
- **Files:** `scenes/Causeway.tscn`, `scenes/Main.tscn`, `scenes/MainMenu.tscn`, `scripts/main_menu.gd`.

### LOG-0024 [loop3/ai] BossZombie + Boss.tscn — telegraphed slam attack

- **Action:** `scripts/boss_zombie.gd` extends `Zombie`. Tracks an `_attack_count`; every 3rd `_set_state(State.ATTACK)` flips into a slam variant. Slam variant: temporarily widens `attack_windup` 0.45 → 1.20 s, `attack_active_window` 0.20 → 0.30 s, scales `damage` × 1.6, swaps the `AttackHitbox` BoxShape3D from a 1.0×1.4×1.4 forward box to a 8.0×1.6×8.0 AOE centered on the boss, and spawns a flat unshaded red disc on the ground that scales from 0.05 → 1.0 over the windup (Tween.TRANS_QUAD ease IN — gentle then accelerating, gives the player a clear "dodge NOW" cue). On exit from ATTACK (whether normal end OR HIT/DEAD interrupt), `_end_attack()` frees the telegraph and restores the saved hitbox/timing/damage.
- **Wiring:** `scenes/Boss.tscn` mirrors Zombie.tscn but with `boss_zombie.gd` attached, slightly bigger collision capsule (0.5 r × 2.1 h), and groups `["zombie", "boss"]`. Sanctum's `SpawnerBoss` now points to `Boss.tscn` instead of `Zombie.tscn` and the boss inherits all the Pumpkinhulk FBX + animation extraction from the parent class.
- **Files:** `scripts/boss_zombie.gd`, `scenes/Boss.tscn`, `scenes/Sanctum.tscn`.

### LOG-0023 [loop3/item] HealOrb pickup

- **Action:** `scenes/HealOrb.tscn` — emissive gold sphere with bob tween + slow yaw spin + warm OmniLight. Area3D pickup (mask = player layer). On overlap: calls `player.heal(35, 30)` (HP, stamina), spawns a gold absorb spark, frees itself. Player got a new `heal()` method that clamps to MAX and emits the matching `hp_changed` / `stamina_changed` signals so the HUD bars animate.
- **Placements:** 2 in Bastion (north corners), 2 in Citadel (sides of the dais), 2 in Sanctum (corners), 2 in Causeway (flanking the Branch).
- **Files:** `scripts/heal_orb.gd`, `scenes/HealOrb.tscn`, `scripts/player_controller.gd`, `scenes/{Main,Citadel,Sanctum,Causeway}.tscn`.

## 2026-05-10 — loop iter 2 — menus, polish, third arena

### LOG-0022 [loop2/scene] Sanctum.tscn — boss chamber

- **Action:** built `scenes/Sanctum.tscn` — circular 28 m disc arena with a thin gold rim torus, four flame braziers (cylinder pedestals + emissive sphere flames + warm OmniLights at 8 m range) at the cardinal points, dense warm fog (density 0.030), almost-black sky with a low warm horizon. Single boss-tier Pumpkinhulk at center (HP 320 / DMG 32, thicker outline). Branch + return Portal sit at opposite corners. Linked from `Citadel.PortalToSanctum` ("Descend to the Sanctum"). Exposed as a third entry in MainMenu.
- **Files:** `scenes/Sanctum.tscn`, `scenes/Citadel.tscn`, `scenes/MainMenu.tscn`, `tests/test_citadel_loads.gd`.

### LOG-0021 [loop2/fx] DamageNumber — floating Label3D on hit

- **Action:** `scripts/damage_number.gd` — Label3D with billboard + outline + tween that floats up `rise_height=1.4` over `lifetime=0.85 s` while fading alpha from 1 → 0 with a 0.25 s delay. Heavy hits use a hotter color (`1.5, 1.1, 0.55`) and font_size 60 vs 44. `combat_manager._on_body_entered` spawns one at the same position as the HitSpark with a small random jitter so successive numbers stack legibly.
- **Files:** `scripts/damage_number.gd`, `scripts/combat_manager.gd`.

### LOG-0020 [loop2/feel] Camera shake + hit-stop on heavy attacks

- **Action:** `camera_rig.gd` exposes `shake(amplitude=0.08, decay=6.0)` — applies a per-frame sin/cos noise translation directly on the inner Camera3D's `position` (not the rig) so shake doesn't leak into player input mapping. Magnitude decays exponentially. `combat_manager` calls `rig.shake(0.13)` on heavy and `rig.shake(0.07)` on light. Heavy hits also call `_apply_hit_stop(0.085)` which sets `Engine.time_scale = 0.18` and restores it via an unpausable timer — the brief slow-mo makes the heavy strike land with weight.
- **Files:** `scripts/camera_rig.gd`, `scripts/combat_manager.gd`.

### LOG-0019 [loop2/ux] MainMenu + GameOver — proper start/death flow

- **Action:** `scenes/MainMenu.tscn` is now `project.godot#main_scene` — startup goes to the menu, not straight into Bastion. Buttons: Bastion / Citadel / Sanctum / Quit, each calling `change_scene_to_file` with mouse-mode set to CAPTURED so the gameplay scene boots into camera-capture state. `scenes/GameOver.tscn` listens for the player's `died` signal (group lookup, late-bind via `await process_frame`), waits 0.9 s for the death-flash to read, then pauses the tree, shows a red-themed Try Again / Main Menu panel.
- **Files:** `scripts/main_menu.gd`, `scripts/game_over.gd`, `scenes/MainMenu.tscn`, `scenes/GameOver.tscn`, `scenes/{Main,Citadel,Sanctum}.tscn`, `project.godot`.

## 2026-05-10 — loop iter 1 — sparks, pause, second arena

### LOG-0018 [loop1/scene] Citadel.tscn — second arena + portal round-trip

- **Action:** built `scenes/Citadel.tscn` — darker palette (almost-black sky, violet ambient, denser warm fog), raised central gold dais, two black step approaches, four 9 m black obelisks at the corners, two gold archways spanning N–S. Heavier enemy mix: Warzombie (HP 90 / DMG 18), 2 Survivors, one boss-tier Pumpkinhulk (HP 200 / DMG 28). Branch sits at the side platform, Portal at the opposite side returns to Bastion.
- **Portal:** new `scenes/Portal.tscn` + `scripts/portal.gd` — gold torus + emissive disc + omni light + Label3D billboard. Body-overlap Area3D arms the prompt, `interact` (E) calls `change_scene_to_file(destination_scene)`. Round-trip: `Main.PortalToCitadel` ↔ `Citadel.PortalBack`.
- **Verify:** `tests/test_citadel_loads.gd` instantiates both scenes through `process_frame` and asserts they wire up — `OK: res://scenes/Main.tscn (16 nodes)`, `OK: res://scenes/Citadel.tscn (15 nodes)`, `PASS test_citadel_loads`.
- **Files:** `scenes/{Citadel.tscn,Portal.tscn,Main.tscn}`, `scripts/portal.gd`, `tests/test_citadel_loads.gd`.

### LOG-0017 [loop1/ux] Pause menu — Esc opens, Resume/Restart/Quit

- **Action:** `scenes/PauseMenu.tscn` + `scripts/pause_menu.gd`. CanvasLayer above HUD with `process_mode = ALWAYS` so it keeps receiving input while `get_tree().paused = true`. Buttons: Resume, Restart Arena (`reload_current_scene`), Quit (`get_tree().quit`). On pause: snapshot mouse-mode and switch to VISIBLE; on resume: restore. Camera rig now early-returns when `get_tree().paused` so it stops capturing the mouse on its own — pause menu owns Esc.
- **Files:** `scripts/pause_menu.gd`, `scenes/PauseMenu.tscn`, `scripts/camera_rig.gd`, `scenes/Main.tscn`, `scenes/Citadel.tscn`.

### LOG-0016 [loop1/fx] HitSpark — particle + flash on attack landing

- **Action:** `scenes/HitSpark.tscn` (GPUParticles3D, 18 particles, lifetime 0.4 s, explosive, sphere meshes with emissive material) + `OmniLight3D` flash, auto-frees in 0.55 s. `scripts/hit_spark.gd` exposes `static func spawn(pos, parent, color)` — combat_manager spawns gold (or hotter on heavy attacks) at the contact midpoint, player_controller spawns red on take_damage. Brief tween fades the flash from energy 5 → 0 in 0.18 s.
- **Files:** `scripts/hit_spark.gd`, `scenes/HitSpark.tscn`, `scripts/combat_manager.gd`, `scripts/player_controller.gd`.

## 2026-05-10 — post-launch — rigged character + animations

### LOG-0015 [post/anim] Mixamo rig wired into player; Idle/Walk/Run/Jump/Attack now animate

- **Action:** copied `mixamo_for_mixamo.fbx` (the auto-rigged download from Mixamo, ~9 MB with embedded textures) into `game/assets/models/character_rigged.fbx`. Repointed `character_config.json#model_path` to it. Mixamo applied a clean 65-bone skeleton named `mixamorig_*` and embedded the textures from our flatten-and-zip upload (LOG-0014).
- **Verify:** new `tests/test_rigged_bones.gd` instantiates the FBX, finds the `Skeleton3D`, prints all hand-related bones, asserts the configured hitbox bone exists, and lists all role→clip mappings. Run: `godot --path game --headless --script tests/test_rigged_bones.gd`. Output: `PASS test_rigged_bones`.
- **Files:** `game/assets/models/character_rigged.fbx`, `game/character_config.json`, `game/tests/test_rigged_bones.gd`.

### LOG-0014 [post/anim] Hitbox bone name: Godot 4 normalizes `:` to `_`

- **Repro:** with the new rigged FBX live, `tests/test_rigged_bones.gd` reported `FAIL: hitbox bone not found on rig: mixamorig:RightHandThumb4`, even though `mixamorig_RightHandThumb4` (idx=38) exists.
- **Root cause:** Godot 4.3's built-in FBX importer rewrites `:` to `_` in bone names because Godot uses `:` as a NodePath separator. So `mixamorig:Hips` in the FBX becomes `mixamorig_Hips` after import, and a `find_bone("mixamorig:RightHandThumb4")` lookup misses. The original `character_config.json` (designed for Maria via Mixamo) had the colon form, which silently fell through `combat_manager._attach_to_bone` and triggered the `_park_hitbox_in_front` fallback (working but unhinged from animation).
- **Fix:** changed `character_config.hitboxes[0].bone_attachment` from `mixamorig:RightHandThumb4` → `mixamorig_RightHandThumb4`. Now the hitbox attaches to the actual right hand at attack time and follows the animation.
- **Files:** `game/character_config.json`.

## 2026-05-10 — post-launch — visual fix

### LOG-0013 [post/shader] Cel-shade was flattening characters to one color — switched to per-surface, source-color preserving

- **Repro:** in-game, every character (player + each zombie) appeared as a single tinted color, losing the FBX's per-surface skin/cloth/hair textures. Zombies reduced to flat green / orange / brown silhouettes; the user confirmed in TH "สีออกไปในทางสีเดียวไปเลยต่อตัวละตร".
- **Root cause (3 compounding):**
  1. **`material_override` masks per-surface materials.** Setting it on a `MeshInstance3D` forces *all* surfaces to use that single material, so character meshes with separate Body/Face/Hair/Cloth surfaces lost their distinct albedos.
  2. **The applier only sampled surface 0** of the source material *and only* if it was a `StandardMaterial3D`. Multi-surface meshes never had their other surfaces' colors read.
  3. **Per-character `palette["tint"]`** was applied as a hard *replacement* of `albedo_tint`, painting the whole mesh in the palette color. Combined with (1) and (2), the final pixel was `palette_tint * shadow_ramp` — no source color survived.
- **Fix:**
  - Rewrote `cel_shade_applier.gd` to walk `mesh.get_surface_count()` and call `set_surface_override_material(i, cel_per_surface)` per surface. `material_override` is explicitly cleared so it can't shadow the per-surface chain.
  - `_inherit_albedo` now reads `BaseMaterial3D.albedo_color` *and* `albedo_texture` from each surface's source material (covers `StandardMaterial3D` + `ORMMaterial3D`).
  - `palette["tint"]` semantics changed from *replacement* to *multiplier* — defaults to white (= no change). Per-character palettes (player in `data_loader.gd`, default in `zombie.gd`, spawner overrides in `Main.tscn`) had `tint` removed so the FBX colors come through.
  - Default lighting ramp in `cel_shade.gdshader` + `cel_shade_default.tres` retuned closer to neutral grey (shadow 0.55→ mid 0.82 → lit 1.0) so the band multiplier no longer hue-shifts the source color.
  - `set_damage_flash` updated to walk `surface_override_material[i]` rather than `material_override`.
  - Spawner now *merges* its palette into the zombie's default palette instead of replacing it, so a single-key override (e.g., `outline_thickness` for the Hulk) keeps the rest of the zombie default.
- **Verify:** Vulkan 240-frame run boots clean; web re-exported; game window relaunched.
- **Caveat (still open):** `character00.fbx` ships with external texture references (`textures/_06.png`, `_07.png`, …, `N00_000_Hair_00_nml.png`) that don't exist on disk, so its surfaces have no albedo data and will still appear near-white even after the fix. Either ship those textures alongside the FBX or apply per-Body/Face/Hair tints.
- **Files:** `scripts/cel_shade_applier.gd`, `shaders/cel_shade.gdshader`, `materials/cel_shade_default.tres`, `scripts/data_loader.gd`, `scripts/zombie.gd`, `scripts/zombie_spawner.gd`, `scenes/Main.tscn`.

## 2026-05-10 — Phase 7 — tests + sign-off

### LOG-0012 [P7/test] PASS test_data_loader, PASS test_zombie_fsm

- **Action:** wrote two `SceneTree`-based headless tests.
  - `tests/test_data_loader.gd` — verifies `character_config.json` exists, `character00.fbx` is importable, `Player.tscn` instantiates with a script-bound DataLoader exposing `play_role`. Also sanity-prints whether the AnimationPlayer resolved on character00.
  - `tests/test_zombie_fsm.gd` — instantiates `Zombie.tscn`, sends `take_damage(999)`, asserts state==DEAD, `died` signal fired, attack hitbox monitoring is off.
- **Run:** `godot --path game --headless --script tests/test_<name>.gd` → both `PASS` with exit 0.
- **Caveat:** `test_data_loader` prints the note `AnimationPlayer not resolved on character00.fbx — animations may be unavailable` because character00 is a VRoid-style mesh-only export (no embedded AnimationPlayer). The Mixamo animation FBXes are still imported into the player's library at runtime, but if the character's skeleton bones don't share Mixamo names (`mixamorig:*`), the animations won't drive the rig. **V1.1 follow-up:** add a Mixamo→VRoid bone-rename pass via `Animation.track_set_path`, OR swap the player to `Maria J J Ong.fbx` which is Mixamo-native.
- **Files:** `tests/test_data_loader.gd`, `tests/test_zombie_fsm.gd`.

## 2026-05-10 — Phase 6 — web export

### LOG-0011 [P6/web] HTTP serve at http://localhost:8060/

- **Action:** `python -m http.server 8060 --directory web_build` — serves `index.html` (4.8 KB), `index.js` (332 KB), `index.pck` (110 MB), `index.wasm` (35 MB), and PWA icons.
- **Verify:** `curl -I http://localhost:8060/index.html` returns `HTTP/1.0 200 OK`.
- **Note:** Python's `http.server` does **not** send COOP/COEP headers, so `SharedArrayBuffer` is unavailable in the browser. We exported with `variant/thread_support=false` so that's the intended path. If a future preset enables threading, switch to a server that sends `Cross-Origin-Opener-Policy: same-origin` + `Cross-Origin-Embedder-Policy: require-corp` (e.g., a small Flask wrapper).

### LOG-0010 [P6/web] Web export succeeded (Vulkan→GL Compatibility)

- **Action:** wrote `game/export_presets.cfg` with a single `Web` preset (`thread_support=false`, `extensions_support=false`, canvas adaptive, output to `../web_build/index.html`). Ran `Godot --headless --export-release "Web" "<abs path to index.html>"`.
- **Result:** packed 100 % of project files (110 MB pck), engine wasm 35 MB, no errors. `project.godot` already routes the **web** rendering method to `gl_compatibility`, so the cel-shade + outline shaders compile against the GLES backend (the `light()` and `cull_front` features used are core, not Forward+-only).
- **Files:** `game/export_presets.cfg`, `web_build/*`.

---

## 2026-05-10 — Phase 4 — arena & spawners

### LOG-0009 [P4/spawn] "Parent node is busy setting up children" on spawner

- **Repro:** `--headless --quit-after 300` on the new arena scene printed 4× `ERROR: Parent node is busy setting up children, add_child() failed.` followed by transform-not-in-tree errors.
- **Root cause:** `ZombieSpawner._ready()` called `spawn_all()` which itself does `get_parent().add_child(z)`. When Main is still wiring up siblings, the spawner's parent isn't accepting `add_child` calls — Godot 4 enforces this to prevent re-entrant tree mutations during `_ready`.
- **Fix:** spawner now `call_deferred("spawn_all")` instead of calling synchronously. Marker positions are sampled before re-parenting. No more parent-busy errors over 800 simulated frames.
- **Files:** `scripts/zombie_spawner.gd`.

### LOG-0008 [P4/scene] Arena rebuilt: walls, pillars, Branch, 4 spawners

- **Action:** rewrote `scenes/Main.tscn` as a 40m square arena (BoxMesh ground, four wall slabs, four corner pillars), plus a central glowing **Branch** (cylinder + interact Area3D) and four `ZombieSpawner` nodes preset to spawn one each of Zombiegirl / Yaku / Survivor / Pumpkinhulk at distinct Marker3D positions. HUD instance + Player instance round it out. Added `scripts/arena.gd` to apply environment cel-shade palette and connect every spawner to the Branch's `rested` signal.
- **Verify:** 800-frame headless run, no script errors, only dummy-renderer surface-count noise.
- **Files:** `scenes/Main.tscn`, `scenes/HUD.tscn`, `scripts/arena.gd`, `scripts/branch.gd`, `scripts/zombie_spawner.gd`, `scripts/hud.gd`.

## 2026-05-10 — Phase 2/3 — combat (zombies & player)

### LOG-0007 [P3/lockon] Player.tscn references future scripts at scene-load

- **Risk noted:** Player.tscn now has `LockOn` + `CameraRig` nodes that reference `lockon_controller.gd` and `camera_rig.gd`. If either script fails to compile, the entire Player scene fails to load — *and so does Main*. Mitigation: scripts written first, editor scan run before Main was rebuilt; future edits to either file should be verified with `--editor --headless --quit` before a Main scene smoke test.
- **Files:** `scenes/Player.tscn`, `scripts/{lockon_controller,camera_rig}.gd`.

### LOG-0006 [P2/parse] zombie.gd: variant-inferred `var qualified` blocked compile

- **Repro:** `--editor --headless --quit` aborted with `Parse Error: The variable type is being inferred from a Variant value` at `zombie.gd:94`. Side-effect: `lockon_controller.gd` failed compile too because it referenced the `Zombie` class which never registered.
- **Root cause:** `var qualified := anim_name if lib_name == "" else "%s/%s" % [lib_name, anim_name]` mixed `StringName` (from `get_animation_library_list()`) with formatted `String`, so the `:=` inferred `Variant` and Godot's "treat warnings as errors" project setting blocked the compile.
- **Fix:** explicit `String(...)` casts on all participants and an explicit `var qualified: String =`. After the fix, `Zombie` registered globally and lock-on resolved cleanly.
- **Files:** `scripts/zombie.gd`.

## 2026-05-10 — Phase 1 — cel-shade renderer

### LOG-0005 [P1/shader] CelShadeApplier class_name unknown until editor scan

- **Repro:** added `CelShadeApplier.apply(...)` in `data_loader.gd::_instantiate_model`. First `--headless` boot threw `SCRIPT ERROR: Invalid call. Nonexistent function 'play_role' in base 'Node'.` 18 times in `_update_animation_state`.
- **Root cause:** GDScript's *global class registry* (used to resolve `class_name CelShadeApplier`) is built when the editor opens the project. `--headless` (game mode) doesn't rebuild it, so `data_loader.gd` failed to compile, no script attached to the `DataLoader` node, the node degenerated to a plain `Node`, and `data_loader.play_role()` calls at runtime hit `Nonexistent function`.
- **Fix:** run `Godot --editor --headless --quit` once after introducing a new `class_name`. Subsequent `--headless` boots find the registered class and the script attaches. Pipeline: editor scan → game smoke test.
- **Files:** `scripts/cel_shade_applier.gd`, `scripts/data_loader.gd`.

### LOG-0004 [P1/shader] cel_shade + outline pipeline added

- **Action:** wrote `shaders/cel_shade.gdshader` (banded N·L, rim, damage_flash uniform) + `shaders/outline.gdshader` (inverted-hull, view-space normal extrude, `cull_front`). Wrapped in `materials/cel_shade_default.tres` and `materials/outline_default.tres`. Added `scripts/cel_shade_applier.gd` (static `apply(root, palette)` + `set_damage_flash(root, amount)`).
- **Wiring:** `data_loader.gd::_instantiate_model` calls `CelShadeApplier.apply(instance, palette)` after adding the model to `ModelContainer`. Outline is a per-MeshInstance3D `material_overlay` so it inherits skinning.
- **Env tuning:** `Main.tscn` WorldEnvironment switched to `tonemap_mode=LINEAR`, glow/SSAO/SSIL/SDFGI disabled, ambient cooled & lowered to 0.35 energy. DirectionalLight3D bumped to 1.1 energy with warm tint.
- **Files:** `shaders/{cel_shade,outline}.gdshader`, `materials/{cel_shade,outline}_default.tres`, `scripts/cel_shade_applier.gd`, `scripts/data_loader.gd`, `scenes/Main.tscn`.

## 2026-05-10 — Phase 0 — bootstrap

### LOG-0003 [P0/import] character00.fbx references missing textures

- **Repro:** `Godot --editor --headless --quit` on first import emits `ERROR: Can't open file from path 'res://assets/models/textures/_06.png'` (and several siblings, plus normal maps). FBX import still completes.
- **Root cause:** `character00.fbx` (anime player model, VRoid-style export) embeds *relative* texture paths to a `textures/` sibling folder that wasn't shipped alongside the FBX in `cell-shade-template\model\`.
- **Fix:** acceptable for V1 — cel-shade pipeline overrides `material_override` per-mesh anyway, so the stock albedo textures are unused. Documented for reference; no code change.
- **Files:** `assets/models/character00.fbx` (.import auto-generated).

### LOG-0002 [P0/import] mesh_get_surface_count parameter "m" is null

- **Repro:** `Godot --headless --quit-after 200` after a clean import prints two `ERROR: Parameter "m" is null. at: mesh_get_surface_count` lines.
- **Root cause:** Godot's *dummy* renderer (used in `--headless`) cannot query surface counts on imported meshes because the rendering server is a no-op. This is an engine-side noise message, not a project defect — confirmed by absence of the error in `--editor --headless --quit` (real renderer).
- **Fix:** none required. Use `--quit-after` runs only as a "did the scene load" smoke test, ignore these two lines.
- **Files:** n/a.

### LOG-0001 [P0/bootstrap] Project copied & imports generated

- **Action:** copied `GeneratedCharacterTemplate` → `game/`, dropped `character00.fbx` into `assets/models/`, copied 5 zombie FBXes into `assets/zombies/`, copied 5 environment pieces into `assets/environment/`.
- **Config:** swapped `character_config.json#model_path` to `res://assets/models/character00.fbx`. Renamed project `CellShadeSoulsLike`. Set `web` rendering method to `gl_compatibility`. Added 4 input actions: `dodge`, `lock_on`, `interact`, `heavy_attack`.
- **Verify:** `--editor --headless --quit` generates `.import` for every asset; subsequent `--headless --quit-after 200` boot finds the model.
- **Files:** `game/project.godot`, `game/character_config.json`, `game/assets/{models,zombies,environment}/`.
