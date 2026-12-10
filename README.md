# Big Fat Fish: Guard the Rice Cooker

A tower defense game built with Godot 4.x GDScript.

## Features

- **Campaign Mode**: 6 chapters with 8 levels each, featuring progressive difficulty and boss battles
- **Endless Overtime**: Infinite waves with strategic choices every 10 waves
- **Deep Dive Roguelite**: Run-based mode with patch selections between levels
- **Comment Fishing**: Daily challenge mode with unique scoring
- **Talent System**: Unlock permanent upgrades using Meal Tickets earned from stars
- **Rice Economy**: Manage resources with leftovers that can spoil into enemies
- **10 Unique Towers**: Each with 2 branching upgrades at level 4
- **10+ Enemy Types**: Each with special abilities that require counterplay
- **Player Abilities**: Active skills that cost rice to use strategically

## Tower Types

1. **Rice Ball Launcher**: Basic projectile tower
2. **Iron Basin Gong**: AoE stun tower  
3. **Rice Cooker Turret**: Damage-over-time specialist
4. **Pufferfish Mine**: Manual detonation burst damage
5. **Jellyfish Coil**: Chain lightning tower
6. **Leftover Fridge**: Slows enemies and stores leftovers
7. **Outsource Fish Office**: Summons helper fish (sometimes slack off)
8. **Anglerfish Lamp**: Reveals hidden enemies, damage aura
9. **Bait Rice Bowl**: Lures rice-hungry enemies
10. **Distillation Tower**: Copies strongest adjacent tower's stats

## Enemy Types

1. **Rice Thief Crab**: Basic melee enemy
2. **Token Nibbler Sardine**: Fast, weak swarm enemy
3. **Mirror Mullet**: Creates decoys that misdirect tower fire
4. **Mold Blob**: Splits into smaller blobs on death
5. **Rate-Limit Snail**: Slows nearby tower attack speed
6. **Persona Loader Squid**: Randomly swaps tower damage types
7. **Clock-Out Clam**: Periodically silences nearby towers
8. **Comment Spammer Gull**: Flying enemy that drops fake rice
9. **Clone Flood**: Zero-leak blockers that appear in huge numbers
10. **Overtime Lobster**: Armored tank enemy

## Special Map Tiles

- **Mirror Tiles**: 20% of shots hit decoys instead of real enemies
- **Paddy Tiles**: Generate +1 rice per wave if left empty
- **Fridge Vents**: Leftover batches adjacent to Fridges last +1 wave

## Controls

- **Mouse**: Select towers, place towers, use abilities
- **Space**: Start next wave early (earns bonus rice)
- **P**: Pause game
- **1-4**: Quick ability hotkeys
- **T**: Toggle 2x speed

## Abilities

1. **Basin Bonk (30 rice)**: Stun enemies along a line for 2 seconds
2. **Big Bite (50 rice)**: Instantly kill all small enemies (HP ≤ 30) in area
3. **Deep Sea Think (Free)**: Slow all enemies by 50% for 6 seconds
4. **I'm Going to Eat (Once per level)**: Towers fire 15% faster for current wave; if no leaks, next wave gives +40 rice and +20% damage

## Installation

1. Install Godot 4.3 or later
2. Clone or download this project
3. Open the project.godot file in Godot
4. Run the MainMenu scene

## Windows campaign smoke test

Open the project in Godot 4.7 to import its assets first. With Python 3.8+
installed, set `GODOT` to the engine executable (or put `godot` on PATH):

```powershell
python qa/run_windowed.py --placement
python qa/run_windowed.py
```

The first command checks tower placement, costs and refunds. The second opens
a muted window and sends mouse events through the menu, tutorial and first
wave. Both use temporary save data. Logs and screenshots stay in the printed
`.100x` run directory; success prints `PLACEMENT_CHECK failures=0` or
`PLAYTEST PASS`.

## Building

The game can be exported to:
- Windows
- macOS
- Linux
- Web (HTML5)

Use Godot's export templates for your target platform.

## Credits

Game Design: Based on the "Big Fat Fish: Guard the Rice Cooker" specification
Programming: GDScript implementation
Art: Programmatic graphics using Godot's drawing API
Sound: Procedural audio generation using Godot's AudioStreamGenerator

## License

This project is for educational and demonstration purposes.

## Build Notes (assembly, 2026-12-06)

Assembled from Opus 5.5's chat output (65 files, ~144K chars across two messages) and verified with Godot 4.7.2: project imports cleanly; MainMenu, LevelSelect, Settings, TalentTree, DeepDiveStart, CommentFishing scenes and the Game scene (6000-frame headless run, waves spawning) all run with zero script errors. Fixes applied during assembly:
- project.godot gained the missing [autoload] entry for Global (scripts/Global.gd); the helper scripts/autoload.gd was removed (not a real Godot mechanism).
- Global.gd: signal/var name clash on "game_paused" resolved (kept the variable, removed the signals); added the missing "enemy_leaked" signal and connected it in Game.gd.
- Created the two projectile scenes Opus referenced but never output (RiceBallProjectile.tscn, BasinProjectile.tscn); added class_name BaseProjectile; renamed BasinProjectile.setup() to setup_basin() (signature clashed with the base class) and fixed its caller in Game.gd.
- Godot 3 -> 4 API fixes: draw_text() -> draw_string() (5 sites), Polygon2D immediate-mode path drawing rewritten as a ribbon polygon, AudioStreamGeneratorPlayback.new() dead code removed.
- AudioManager: static entry points now route through a lazily created singleton instance (the generated code called get_tree() from static functions and assumed scene nodes that exist in no scene; players are now created in _ready as a fallback).
- Scene repairs: phantom font resource (res://assets/fonts/default_font.tres) and phantom "StarTexture"/SubResource("DefaultFont") references stripped (Godot falls back to its built-in font); ui_theme.tres rewritten as a minimal valid Theme; Game.tscn now instances HUD.tscn and PauseMenu.tscn properly (they were bare script nodes missing all children); PauseMenu.tscn/Settings.tscn button parent paths fixed (Panel/VBoxContainer); Map.gd builds its TileSet in code (the scene referenced a SubResource that was never output); generated a placeholder assets/icon.png.
- Typos fixed: "CallableCallable" (TalentTree.gd), "ifattack_cooldown" (BaseTower.gd), an empty match branch in BaseEnemy.gd, HUD button.icon assignments given emoji strings (now button.text).
- Known cosmetic state: all art is code-drawn placeholders as specified; in-game HUD labels render at the top-left (functional, just compact). Map is a 1280x960 playfield inside the 1920x1080 window.

## Update (2026-12-06, evening): HUD layout fix

Root cause found after delivery: the HUD and PauseMenu are Control nodes under the Node2D game root, and under a non-Control parent a Control's anchors do not give it a size, so the HUD stayed 0x0 and every label piled into the top-left corner. Fixed by sizing the HUD and PauseMenu to the viewport explicitly in _ready() (with a size_changed follow-up). Verified with a real windowed run: top bar now spans the full width (Rice / Bowls / Wave / Leftovers) and the tower/ability/speed buttons sit along the bottom.

## UI Beautification Pass (2026-12-06)
Opus 5.5's second pass (18 files): full Theme (deep-sea navy + rice white + cooker gold), menu mascot, rebuilt HUD (top resource bar with icons + bowls progress bar, 10-button tower grid with costs, ability panel with costs, dialogue bar with mascot icon), chapter-tinted map drawing with spawn/cooker art, styled popups and level select. Assembly repairs on top of the first build's notes: Opus's regenerated Game.gd reintroduced three already-fixed bugs (removed again: game_paused/game_resumed connects, $TowerSelector, basin.setup call); its new Map.gd omitted helper functions (clear_map, generate_paths_for_chapter, generate_special_tiles, _tile_to_pixel, _get_side_position, is_buildable, get_paths, code-built TileSet) which were grafted back from the verified v1 Map.gd; inline GDScript sub-resources in MainMenu.tscn/HUD.tscn were extracted to scenes/MenuMascot.gd and scenes/MascotIcon.gd; phantom FontFile/FontVariation sub-resources removed; every scene's node parent paths were corrected to the full paths the scripts expect (Opus consistently writes one level short); draw_ellipse() helpers renamed (clash with CanvasItem); HUD re-gained explicit viewport sizing; bowls progress bar max set to 20. Verified with Godot 4.7.2: import clean; all scenes zero-error; Game scene 6000 frames zero-error; windowed screenshots confirm the new menu and HUD.

## Art Integration Pass (2026-12-06)
- Real AI-generated art added under `assets/art/`: `menu_keyart.png` (main-menu key art: the Big Fat Fish whale-girl mascot, fan-derivative design based on the canonical meme character — blue wavy hair, maid headdress, fin ears, whale-emblem apron, steel basin helmet, hugging the rice cooker), `game_bg.png` (underwater background), `mascot_avatar.png` (HUD dialogue portrait).
- MainMenu shows the key art full-window; Game/LevelSelect/Pause/Victory/Defeat use `game_bg.png` (dimmed behind popups). Map tiles/path are translucent over the background so the playfield fills the whole 1920x1080 window.
- Assembly fixes by Muse: re-applied the viewport-fit sizing to HUD.gd and PauseMenu.gd (Opus's rewrite dropped it again — without it the HUD collapses to the top-left corner); removed the now-unused MenuMascot.gd / MascotIcon.gd.
- Verified with Godot 4.7.2: import clean; MainMenu, LevelSelect and Game (6000 frames) run with zero script errors; windowed screenshots confirm layout.

## Sprite Pass + Tower Bug Fixes (2026-12-06, evening)
- Real sprites added under `assets/art/sprites/`: 4 towers (rice-ball catapult, basin gong, rice-cooker cannon, pufferfish mine) and 6 enemies (crab thief, sardine, mirror fish, mold blob, clock snail, loading squid), cut from AI-generated sheets with white-to-alpha processing. BaseTower.gd / BaseEnemy.gd draw the sprite via the existing $Sprite node when the file exists and fall back to the old code-drawn circles otherwise.
- Critical bug found while wiring the sprites (towers could never fire in the shipped build): BaseTower.tscn declared its RangeCircle as a CircleShape2D (a Resource, not a node), which broke the whole tower scene load — FireTimer/Sprite never resolved, setup crashed, towers never shot. Fixed by removing the dead RangeCircle node (it was write-only) and guarding setup for pre-_ready calls (TowerFactory/WaveSpawner call setup before add_child, so @onready vars are null there). Same pre-_ready guard applied to BaseEnemy's $Sprite access.
- Data gap fixed: pufferfish_mine had no `fire_interval`/`range` in GameData, which crashed setup and every _process frame; added fire_interval 1.0 / range 2.5 and made tower stat access defensive (.get with defaults).
- Verified with Godot 4.7.2: sprite test scene (all 10 units) zero errors; live Game test builds two towers, deducts rice, and fires on a crab in range — zero script errors.

## Mascot-as-Tower Redesign (2026-12-06)
- All 10 towers are now jobs of the Big Fat Fish herself: BaseTower renders the chibi mascot sprite (`assets/art/sprites/mascot_chibi.png`, cut from the Q-version three-view sheet) with a per-job tint, an emoji job badge at her feet, and gold level pips; she bobs idly and hops when firing. Display names in GameData are now job titles (Rice Ball Pitcher Fish, Basin Gong Fish, Cooker Guard Fish, Mine Planter Fish, Jellyfish Keeper Fish, Fridge Fish, Office Fish, Lamp Fish, Bait Bowl Fish, Head Chef Fish); HUD build buttons use the short names + cost.
- GameData now defines all 10 towers (previously only 4 had data and the other 6 buttons were permanently disabled); the 6 completed entries use the balance-sheet costs/stats. The pufferfish_mine fire_interval=1.0 fix is preserved.
- Assembly fixes by Muse: Opus's new _fit_to_viewport() only set scale/position but never the Control size, collapsing the HUD again — added `size = DESIGN_SIZE` in HUD.gd and PauseMenu.gd.
- Placement rule (by design): towers need a buildable tile with "foot room" — tiles adjacent to the path reject placement.
- Verified on Godot 4.7.2: import clean, Game 6000 frames zero-error, live windowed test placed mascot towers (rice deducted, hire barks shown) and enemies stopped leaking past her position.

## Job Sprite Frames (2026-12-06)
- All 10 mascot jobs now have their own 4-frame action strips (idle -> wind-up -> attack -> recovery), generated from each job's three-view design: assets/art/sprites/jobs/<tower_id>/f0.png..f3.png (transparent PNGs, 512px tall, bottom-aligned on a common canvas). Raw strips live in art-v2/jobs/*_actions.png.
- BaseTower.gd loads the job's frames when present (falls back to the generic chibi sprite otherwise): idle frame at rest, attack frames play on fire (0.12s per frame), and non-firing support towers (Fridge/Lamp/Bait) replay their action as an ambient flourish every ~7s. The emoji job badge is hidden when job art is used, and the per-job tint is dropped (the art carries its own identity).
- Verified on Godot 4.7.2: import clean, Game 6000 frames zero-error, live windowed test placed two different jobs (Pitcher + Gong) with distinct sprites, correct costs and hire barks.

## Video Sprite Frames (2026-12-06)
- 7 of 10 jobs now use 8-frame animations extracted from generated action videos, sampled strictly inside ONE complete action cycle (dense 4fps scan first; sampling across cycles caused glitchy loops). Sets live in assets/art/sprites/jobs/<tower_id>_video/frame_0..7.png; BaseTower.gd prefers them and falls back to the 4-frame strips. Step time 0.08s for 8-frame sets.
- Done: all 10 jobs (pitcher, gong, cooker, mine, jellyfish, fridge, office, lamp, bait bowl, head chef). The jellyfish set was redone with the three-view front as reference (fin ears, no waist bow, jellyfish pet visible) after the first attempt drifted.

## Idle Animations (2026-12-06)
- Jobs can now have an 8-frame idle loop in assets/art/sprites/jobs/<tower_id>_idle/frame_0..7.png, extracted from idle videos (one calm ~2.25s window). BaseTower.gd plays them ping-pong (0.14s/step) whenever the tower is not attacking; support towers still do their 7s ambient flourish on top.
- Done: all 10 jobs (pitcher, gong, cooker, mine, jellyfish, fridge, office, lamp, bait bowl, head chef). Every tower now has both an 8-frame action set and an 8-frame idle loop.

## Side & Back Views (2026-12-06, in progress)
- Towers now face their target: BaseTower.gd keeps per-view frame sets (front/side/back) for both action and idle, switches by target direction (steeply above = back, mostly sideways = side with flip_h for left), and rescales per view. Folders: <tower_id>_video_side/_back and <tower_id>_idle_side/_back.
- COMPLETE: all 10 jobs have all 4 side/back sets (40/40) on top of their front action+idle sets — every tower now has 6 animation sets (front/side/back x action/idle), 48 frames total. Verified live: pitcher turns her back when the crab is above her. Note: in the cooker back-action video the model wears the cooker like a backpack; steam blast reads well from behind. Side/back project finished 2026-12-06. Also: view scale is now height-based (CHIBI_TARGET_HEIGHT 88) so all views/jobs render at one consistent height — this also fixed the lamp tower rendering smaller than the others.

## QA Fix Round (2026-12-06)
Full acceptance pass over all 60 animation sets (completeness, keying, alignment + visual sheets + in-game test). Top-3 flaws redone with stricter prompts: jellyfish back action (jellyfish stays small; the full-frame zap-flash frames at t=4.6-5.2 cannot be keyed, so the set samples the bolt-forming and post-flash frames instead), bait back action (body stays squarely back-facing; only the bowl rises), pitcher back action (over-shoulder throw, face never visible). All verified zero-error.

## QA Fix Round 2 (2026-12-06)
Remaining minor flaws redone: cooker back action (cooker hugged in front, no backpack), lamp front action (short rod, bulb close beside her head; canvas 667->571), lamp side idle (glowing bulb present at rod end), jellyfish front idle (plain apron, no waist bow), bait back idle (red packet prop gone; sampled segment is 3/4-back), office back idle (sampled the 3/4 segment where the misplaced back tie is not visible). Still open: office back ACTION still shows the tie tail on her back in its square-back frames.

## QA Fix Round 3 (2026-12-06) — all QA flaws closed
Office back action: the video model insisted on drawing the red tie tail on her back across 3 generations, so the extracted frames were pixel-fixed instead — the tie patch in the central back band (bright-red and dark warm-shadow parts) was repainted from neighbouring hair/dress pixels; the red stamp in her hand is outside the band and untouched. Verified: ~0 warm-red pixels remain in the band, Godot zero-error. This closes every flaw from the acceptance pass.

## Enemy Walk Animations (2026-12-06)
- Pipeline (same approved standard as towers): Q版 three-view side crop -> walk-cycle video (treadmill, in place, facing right) -> dense-scan -> 8 frames from one cycle window -> flood-key/cleanup -> common-scale normalization -> assets/art/sprites/enemies/<id>_walk/frame_0..7.png.
- BaseEnemy.gd: setup() loads the walk set when present (takes precedence over the static sprite), _process advances frames every 0.11s and flips the sprite by movement direction. Enemies without a walk set keep their static sprite.
- Done: the 6 original enemies (crab, sardine, mullet, mold, snail, squid). Queued: 20 new enemies + 6 alternate bosses + 4 unsprited originals (30 sets), 6 per round.
- Note: crab walk video design drifts after ~5s (eyestalk morphs) — frames were sampled from the clean first cycle (0.5-3.0s).

## Enemy Walk Views (2026-12-07)
- Enemies now have per-view walk sets like the towers: <id>_walk (side), <id>_walk_front, <id>_walk_back. BaseEnemy.gd picks the set by movement direction (steeply up = back, steeply down = front, otherwise side with flip_h) and falls back to any available set, then to the static sprite.
- Done: crab, sardine, mullet have all 3 views; mold, snail, squid have side only. Total progress: 12 / 108 sets. Sardine "back" set is drawn top-down (dorsal view) — reads fine in game.
- 2026-12-07 batch: mold_blob, rate_limit_snail, persona_loader_squid front+back walk sets added — reference views re-cropped from the new transparent three-view sheets (art-v2/enemies/transparent/), frames extracted with the v4 keying path (extract_enemy.py tight=7), opaque fractions steady (mold 0.52-0.62, snail 0.74-0.77, squid 0.36-0.44), magenta-checked clean. All 6 original enemies now have all 3 views. Total progress: 18 / 108 sets. Note: the mold back-view video drew a faint smile crease on its back — subtle at game size, kept.
- 2026-12-07 batch 2 (Chapter 1): bubble_wrap_blowfish, shallow_skimmer, pebble_mimic front+side walk sets added (refs cropped from the transparent sheets; skimmer/pebble side refs flipped to face right). Opaque fractions steady (blowfish 0.58-0.63, skimmer 0.43-0.52, pebble 0.58-0.67), magenta-checked clean, Godot zero errors. Total progress: 24 / 108 sets.
- 2026-12-07 batch 3 (Chapter 1 complete): dewdrop_darter all 3 views + backs of bubble_wrap_blowfish, shallow_skimmer, pebble_mimic. Made via the Magpie strip method (video quota exhausted): one transparent 6-frame sprite strip per set from the view reference, sliced by alpha-valley cuts (qa/strip_extract.py; bbox must come from the alpha channel, not PIL getbbox). BaseEnemy.gd loader generalised: accepts any set with >= 4 frames (was exactly 8). All strips true-alpha (corners 0), fractions steady, magenta-checked (backs faceless), Godot zero errors. Chapter 1 enemies now have all 3 views. Total progress: 30 / 108 sets (strip sets have 6 frames).
- 2026-12-07 final push (batches 4-10, Magpie strip method throughout, driver: qa/strip_driver.py + qa/strip_jobs.json, refs for all 26 remaining enemies cropped from the transparent sheets, 5 left-facing side refs flipped): Chapters 2-6, the 4 older GameData enemies and all 6 alternate bosses completed. Disk-verified: 108 / 108 walk sets, every set >= 6 frames, per-chapter magenta spot-checks clean (all backs faceless), Godot 4.7.2 import + Game run zero errors. ALL 36 enemies now have front/side/back walk animations.

## Texture Size Optimization (2026-12-07)

Sprite frames were stored at ~640px tall while the game displays enemies at 44px and towers at 88px. One optimization pass (script by Croli Opus 5.5, run and verified locally) shrank the shipped art from **683.10 MB to 110.49 MB (16.2%)** with zero code changes — every file kept its exact path and name:

| Category | Files | Before | After |
|---|---|---|---|
| Enemy frames (`assets/art/sprites/enemies/`) | 1566 | 522.42 MB | 69.17 MB |
| Tower job frames (`assets/art/sprites/jobs/`) | 528 | 153.14 MB | 34.76 MB |
| Tower statics + mascot (`sprites/towers/`, `mascot_chibi.png`) | 5 | 0.97 MB | 0.38 MB |
| Fullscreen art (`menu_keyart`, `game_bg`, `mascot_avatar`) | 3 | 6.57 MB | 6.19 MB |

Rules: shrink-only, never upscale; enemy frames capped at 192px tall, tower/job frames at 256px tall (3-4x display size, headroom for zoom/HiDPI); frames in the same animation folder share one scale factor so relative sizes inside a set are preserved; fullscreen art is NOT resized, only losslessly recompressed (pixel-identical verified); PNG alpha preserved throughout.

**Originals are kept outside the project** (not shipped): `~/workspace/apps/croli/art-originals/sprites/` holds the full pre-optimization `sprites/` tree (3,982 files, 2,099 PNGs, 711,228,430 bytes, file list verified identical to the pre-optimization project). The raw strips/sheets in `art-v2/` were never part of the package. To restore an original, copy it back over the same relative path and re-run the script only if you want it re-shrunk.

Tooling: `optimize_textures.py` in the project root (Python + Pillow). It is idempotent — `.texture_opt_manifest.json` records original/processed sizes, and a second run skips all 2,102 files with no further quality loss. `python optimize_textures.py --dry-run` previews the plan. Godot `.import` files are never touched; Godot re-imports at the new sizes automatically.

Import-settings note (from Opus 5.5): Compress Mode stays Lossless (VRAM compression blocks on translucent edges; lossy WebP saves package size only, and the package is already ~118 MB). Verified after the pass on Godot 4.7.2: import clean, Game scene 6000-frame headless run zero script errors, windowed run shows towers/enemies/avatar/background rendering normally.

## Mipmaps Enabled (2026-12-07, follow-up)

Following Opus 5.5's recommendation: all 2,099 sprite textures (`assets/art/sprites/**`) now have `mipmaps/generate=true` in their `.import` files, and `project.godot` sets `rendering/textures/canvas_textures/default_texture_filter=3` (Linear Mipmap). The three fullscreen images keep mipmaps off (they display ~1:1). The `.import` change was applied as the single `mipmaps/generate` line — exactly what the editor's Import dock writes — with a full backup at `~/workspace/apps/croli/import-settings-backup-20261207.tar.gz`, then Godot re-imported everything itself. Verified: runtime check shows sprite textures report `has_mipmaps=true` (fullscreen `false`); imported texture data grew 92.3 MB -> 132.6 MB (the expected ~1/3 mip chain — this affects GPU memory and exported PCK size, not the source PNGs or this zip); `process/fix_alpha_border` stays on, so no dark fringes; Game scene 6000-frame headless run zero script errors; windowed spot check shows tower and enemy sprites with clean edges.

## UI / Menu / HUD Art Polish (2026-12-07)

A pure-visual pass by Croli Opus 5 Medium (assembled and verified by Muse; backup at `godot-full-v4-backup/`). No gameplay logic, signals, public APIs, asset sizes or import settings were changed — only these 17 files: `assets/ui_theme.tres`, `MainMenu`, `LevelSelect`, `LevelButton`, `HUD`, `PauseMenu`, `Settings`, `VictoryScreen`, `DefeatScreen` (`.tscn` + `.gd` each; `DefeatScreen.gd` came back byte-identical).

- **Theme**: one design language — deep-sea navy panels, rice-white text, cooker gold-orange accent. Buttons gained shadows and a gold hover border, pressed = gold fill with dark text, disabled is properly greyed; panels, progress bars and sliders were re-tuned to match (corner radius 12/18, unified shadow offsets).
- **Main menu**: the title box is gone — the title/subtitle/tagline now sit directly on the key art over soft shade bands (96px gold title with outline + shadow). CAMPAIGN is the gold primary button, the middle modes are secondary, QUIT is a quiet text button; buttons gently scale on hover and the page fades in.
- **Level select**: chapter banner with a `CHAPTER 0X / 06` kicker and a chapter-coloured accent bar (chapter colours also tint each level card's top accent strip). Level cards are 196x196: big centred number, a fixed 3-star row (gold ★ earned / dim ☆ not earned, via a RichTextLabel), locked cards show 🔒 LOCKED and are pressed dark — unlocked / cleared / locked read at a glance. Back is the gold-bordered primary in the nav bar.
- **HUD**: top bar resource groups are separated by thin dividers, the bowls bar is taller (20px) with a border and keeps its red/yellow/green fill logic; Next Wave lights up gold when available. Tower buttons are taller (68px) with clearer name/price lines; ability buttons are gold-bordered when usable, dim via modulate when rice is short (new `_refresh_ability_affordability()`, which never overrides cooldown text or the used-up Eat button), and keep the cooldown countdown. The dialogue avatar sits in a gold frame; the centre message label gained a dark backing panel. Assembly fix by Muse: Opus's wider tower-button text overflowed the tower panel and slid the 5th column under the dialogue panel — the tower panel was widened slightly (0.36 -> 0.398 of the width, dialogue panel shifted to match) and tower font set to 14px, so all 10 buttons sit fully inside their panel.
- **Popups, one language**: Pause / Victory / Defeat / Settings all share the same panel width (0.30-0.70), gold-rimmed panel, dim layer (alpha 0.70) and a gold primary action (Resume / Next / Restart / Back). Pause gained the subtitle "The rice cooker is safe... for now." Victory stars are 64px and un-earned stars now show as dim ☆ placeholders instead of vanishing. Settings was rebuilt properly: fullscreen background + dim, a SETTINGS title, tidy icon-labelled slider rows, and its Godot 3-era `custom_font_sizes` properties were replaced with `theme_override_*` (the same legacy properties were also removed from LevelButton).

Verified on Godot 4.7.2: import clean; MainMenu, LevelSelect, Settings, PauseMenu, VictoryScreen, DefeatScreen, TalentTree, DeepDiveStart, CommentFishing and Game (6000-frame headless run) all run with zero script errors; windowed 1920x1080 screenshots of the main menu, level select, in-game HUD and pause popup were inspected individually. Regression checks: Game.gd untouched (no `$TowerSelector`, no `game_paused`/`game_resumed` connects, `setup_basin` intact), `HUD.gd`/`PauseMenu.gd` keep `size = DESIGN_SIZE` in `_fit_to_viewport()`, `pufferfish_mine` fire_interval is still 1.0, all edited `.tscn` load_steps and parent paths check out, no phantom resources, no inline GDScript sub-resources.

## Bright Q-Style UI + New Art (2026-12-07, follow-up)

Sato's verdict on the navy UI round: too dark, and the deep-sea style clashed with the game's Q版 chibi art. This round replaces the three fullscreen textures and re-skins the whole UI to a medium-bright Q palette (backup at `godot-full-v5-backup/`).

- **New textures** (same filenames, same pixel sizes, generated with the chibi mascot `mascot_chibi.png` as the design reference; candidates kept in `~/workspace/apps/croli/art-v3-bright-q/` — Sato picked the medium-brightness v2 after v1 came out too bright): `menu_keyart.png` (chibi Big Fat Fish with basin helmet hugging the rice cooker in a sunny underwater canteen), `game_bg.png` (bright shallow-sea background, centre kept clean for the grid), `mascot_avatar.png` (chibi bust portrait on cream).
- **UI re-skin** by Croli Opus 5 Medium in 5 small batches, assembled and verified by Muse; only the same UI files changed (theme + MainMenu/LevelSelect/LevelButton/HUD/PauseMenu/Settings/Victory/Defeat, `.tscn`/`.gd`; MainMenu.gd, PauseMenu.gd, Settings.gd, DefeatScreen.gd byte-identical). Palette: cream panels Color(0.97, 0.94, 0.86) with sea-blue borders Color(0.20, 0.52, 0.66), dark sea-navy text Color(0.08, 0.23, 0.33), light-aqua secondary buttons, gold primaries kept, popup dim softened to alpha 0.45. Main menu's dark shade bands were removed; the title is now dark navy with a cream outline straight on the bright key art. Locked level cards are light grey-blue instead of near-black. HUD panels are translucent cream; the affordability dim modulate is now Color(0.72, 0.75, 0.78, 0.8). The tower-panel overflow fix from the previous round was explicitly preserved (TowerPanel anchor_right 0.398, DialoguePanel anchor_left 0.403, tower font 14).
- Assembly catch: Opus's first DefeatScreen.tscn contained a corrupted token (`shadow_size = seguir`); Opus self-issued a corrected file, which is the version assembled here (verified: token gone, load_steps 8/8).

Verified on Godot 4.7.2: import clean; all major scenes plus a 6000-frame Game run with zero script errors; windowed 1920x1080 screenshots of menu / level select / HUD / pause inspected — the whole game now reads as one bright Q-style package. Regression checks pass (Game.gd untouched, `size = DESIGN_SIZE` kept, pufferfish_mine fire_interval 1.0, project.godot identical).

## Rounded Font: ZCOOL KuaiLe (2026-12-07)

The whole game now uses **ZCOOL KuaiLe** （站酷快乐体， free for commercial use, from Google Fonts) instead of the engine's default fallback font — a rounded, playful face that matches the Q-style art. The font file ships in the project at `assets/fonts/ZCOOLKuaiLe-Regular.ttf` (1.5 MB) and is wired in two places: `ui_theme.tres` sets it as the theme's `default_font` (menus, HUD, popups, dialogue), and `project.godot` sets `gui/theme/custom_font` to the same file, which also makes `ThemeDB.fallback_font` return KuaiLe — so the three direct-draw text spots (`BaseEnemy` fallback icon, `RiceBallProjectile` 🍙, `BaitRice` 🍚) use it too with no code changes. Verified with a dedicated draw test: Chinese （大肥鱼守饭锅）, Latin, digits and emoji all render through the fallback chain with no tofu boxes (note: KuaiLe's digit "0" is a rounded-corner rectangle by design, not a missing glyph). Font sizes were not changed; windowed screenshots of menu / level select / HUD / pause confirm no overflow — the longest tower names (Cooker Guard, Mine Planter) still fit their buttons.

## Full Simplified-Chinese Localization (2026-12-07)

Every player-visible string is now Simplified Chinese (backup of the pre-localization build at `godot-full-v6-backup/`). Inventory first: ~1,124 raw string literals across code/scenes, of which the player-visible set was translated via an exact-match replacement pass (245 entries, script kept at `~/workspace/apps/croli/qa/localize.py`) plus hand fixes. Coverage: main menu (title is now 大肥鱼 / 守饭锅）, level select （饭票， 第 N 章 + the six chapter names in Global: 镜子浅滩 / 稻田礁 / 剩饭冰箱沟 / 外包海带办公室 / 评论区溪流 / 无底上下文）, settings, pause, victory/defeat, HUD （米/碗/第 N 波/速度/下一波/暂停）, all 10 tower jobs with jobs, upgrade-branch names and descriptions, all 10 enemies + 6 bosses （魔镜、无底碗鳝、冰箱霉王、外包商、评论区克拉肯、吞金兽）, 4 abilities （铁盆哐当、啊呜大咬、深海思考、沃要去吃饭了……), talents, Deep Dive patches, Endless choices, Comment Fishing, achievements (10) and tutorial steps (8). Big Fat Fish's barks keep her voice: she calls herself 沃 and the player 鱼片， with signature lines like 「不胖不胖，沃是标准鲸鱼体型」 and 「沃要去吃饭了，测试做完叫沃」. Two implementation notes: VictoryScreen's star line dropped the English plural `%s` trick (`你获得了 %d 颗星！`), and the ability cooldown suffix is now `%d 秒`. Known pre-existing quirk, unchanged by this pass: TutorialSystem is never instantiated or called by any scene in the current build, so its (translated) messages do not appear in-game yet — wiring it up is a separate feature task.

Verified on Godot 4.7.2: import clean; 10 scenes headless + 6000-frame Game run, zero script errors; windowed screenshots of menu / level select / HUD / pause inspected — all Chinese, no tofu, no overflow (Chinese being shorter than English, buttons have more headroom than before).

## 关卡全重做（2026-12-07，Opus 设计 + 章节背景图）
- 地图（scenes/Map.gd 重写）：每章一种路线原型——1章单 S 弯单路（密度 .78)、2章双 S 单路（.74)、3章双路（.70)、4章一横一竖交叉（.68)、5章三路（.64)、6章三路混合（.62)；Boss 关 +1 路（上限 3）密度 -.04，章内第 5 关起再 -.03；每路长度 ≥24 格，level 做种确定性生成；特殊格按章混合（4章 paddy+mirror、6章三合一）；绘制配色按章节查表（路径/可建/特殊格随主题变色，特殊格按种类上色）。
- 波次（GameData.gd 的 ROSTERS + generate_wave_composition 重做）：每章第 1 关只出 2 种敌人（主题敌人+基础敌人），之后每关最多新增 1 种；base_count 按定位分档（快脆 6-10 / 标准 4-6 / 慢硬 2-4 / 龙虾 1-2）；节奏曲线：每 4 波喘息（×0.7）、第 5 波与倒数第 2 波尖峰（坦克 ×1.5)、末波决战（×1.3)，章节系数 0.9/1.0/1.05/1.1/1.15/1.25，每波上限 40；Boss 只在 Boss 关最后一波出现。GameData 新增 get_wave_count（与 LevelGenerator 规则一致）。
- 关卡参数（LevelGenerator.gd）：波数 = 第 1 章前 3 关 8 波 / 普通 10 / Boss 12；开局米 = 150+(章-1)×40+(关-1)×10;Boss 关碗 25（普通 20）。DifficultyScaler 同步新曲线（48 关约 2.6 倍）。
- 接线修正（组装时）：Game.gd 胜利判定与 HUD 波数显示改用 GameData.get_wave_count（原写死 10/12 与新 8 波关冲突）；Game._ready 现在按 LevelGenerator 设定每关开局米/碗（此前 LevelGenerator 无人调用、米碗靠 Global 默认值且跨关不重置）；HUD 碗数上限改为按本关初始碗数显示（Boss 关 25/25）。
- 章节背景：新增 assets/art/bg_ch1..6.png（镜子浅滩/稻田礁/冰箱沟/海带办公室/评论区溪流/无底上下文，2048×1152 中明亮 Q 版），Game.gd 按章节切换战场背景；菜单等其它界面仍用原 game_bg.png。
- 验证：48 关数据校验脚本全过（波数/米/碗/Boss 位置/路线长度/特殊格种类）；同关地图跨进程确定性一致；Godot 4.7.2 导入干净，主要场景 + Game 6000 帧零脚本错误；截图抽查第 1/17/48 关。改前备份：godot-full-v7-backup。注意：Opus 输出的 GameData/LevelGenerator 基于汉化前旧稿，组装时已重跑中文化并恢复埋雷鱼 fire_interval=1.0。

## 难度上调（2026-12-07，Sato 反馈偏简单后）
- 血量成长接入实战：GameData.get_enemy_hp_multiplier(level, wave) = 章内每关 +6% × 每波 +2%，在 BaseEnemy.setup 里叠加到原有章节倍率（×1.35^(章-1)）之上；第 48 关第 12 波约为第 41 关第 1 波的 ×1.73。
- 中后期数量系数上调：章节系数 3/4/5/6 章 1.05/1.1/1.15/1.25 → 1.12/1.22/1.32/1.45（1、2 章不动，保教学节奏），每波上限仍 40。
- 多路分流修复：WaveSpawner 原来只用第 1 条路线出怪（3、4、5、6 章的多路地图形同虚设），改为轮流在各条路线出怪，多路章节现在必须分兵防守。
- 验证：导入干净，Game 6000 帧零脚本错误；第 17 关实测敌人从第二条路线（顶部）进场，蜗牛 HP 145 = 80×1.35² 符合公式。备份：godot-full-v8-backup。

## 战场绘制精修（2026-12-07，Sato 反馈关卡不够好看）
只改 scenes/Map.gd 的绘制层（布局/数据未动）：路线改为圆头拐点+柔和投影+中央虚点小径（原为方头色带、拐角突出）；可建格改为圆角磨砂垫+中心露珠点（原为直角方框）；特殊格改为圆角垫+新图标（镜面=菱形白芯、稻田=秧苗、冰箱口=雪花）；出生点加白色光环；全图撒 52 个确定性星光/气泡微装饰。备份：godot-full-v9-backup。注：Godot 4 里绘制 StyleBox 的函数名是 draw_style_box（不是 draw_stylebox）。
