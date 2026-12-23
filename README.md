# Senior Citizen Derby

A 12-racer arcade game built with **Godot 4.6** and Jolt Physics. Pick one of 11 rides and race around the dog park or down the nursing-home hallway. The active ragdolls try to hold their poses while the vehicles turn, jump and collide.

Open the folder in Godot (Project Manager > Import > pick `project.godot`) and press **F5**.

## Controls

| Action | Keyboard | Gamepad |
|---|---|---|
| Accelerate | W / Up | Right trigger |
| Brake / reverse (hops off if riding) | S / Down | Left trigger |
| Steer | A, D / Left, Right | Left stick |
| Drift (hold while steering) | Shift | RB / R1 |
| Hop on / off the cart (coast) | Space | A / Cross |
| Bail out | E | Y / Triangle |
| Respawn at the last checkpoint | Hold R | Hold Back / Select |
| Nitro (hold) | F | Click either stick |
| Use item | Q / Ctrl | X / Square |
| Hold for race order | Tab | LB / L1 |
| Cycle camera or skip a limb shot | C | B / Circle |
| Pause or resume | Esc | Start |
| Race again after finishing | R | Back / Select |
| Change racer after finishing | Esc | Start |
| Fullscreen on/off (starts fullscreen) | F11 or Alt+Enter | |

Rebind driving controls in **Project > Project Settings > Input Map**. The game adds `use_item`, `boost` (nitro) and `standings` at startup if they have no project binding.

## How it plays

* **Launch** — Press the accelerator when the countdown prompt turns green and hold through GO for a 0.8 s boost. Holding gas from the start misses the timing window.
* **Steering and brakes** — Small stick inputs make fine adjustments. Heavier vehicles take longer to turn in. The brake takes priority over the accelerator. Release the accelerator and hold the brake for 0.23 s at a stop to reverse. The normal reverse limit is 8 km/h.
* **Drift** — Hold Shift or RB and steer into a bend. Stay on the accelerator for a wide sweep or lift off to turn more sharply. Each charge lights a segment by the speedometer and plays a higher note. Release the drift button while grounded to boost. Brief corrections preserve your charge. Braking, straightening for more than 0.32 s or losing contact for more than 0.35 s cancels it.

  | Charge time | Boost |
  |---|---|
  | 0.6 s | 1.0 s |
  | 1.4 s | 1.8 s |
  | 2.3 s | 2.8 s |

* **Nitro** — Every racer has a tank, shown under the speedometer. Hold F (or click a stick) to burn it: 2 to 3x push, 50 to 90% higher top speed, flames and a wider camera, depending on the racer's Nitro stat. It lasts about 2 to 5 s and refills on its own when you let go. Braking cuts it. Boosting into a wall usually means a wipeout. Bots fire theirs on clear straights (`tank_chance` on the AI node).
  The **Nitro Tank** item and drift boosts are extra: they don't use the tank. Slow Race has no tank (`nitro_tank_enabled` on the vehicle), only those two, scaled down with everything else.
* **Pushing:** Fred runs behind the cart (top speed `top_speed_kmh`, 24 km/h). His push-run
  animation speeds up with the cart and leans into turns.
* **Riding:** press Space at speed and Fred hops onto the back of the cart for a little kick and a
  long coast. You can't accelerate while riding, steering is softer, and crashes hurt 1.5x more.
* **Health ("Fred's hips"):** wall hits, hard landings and bumps (including the speed bumps and the
  other cart) take health, and every hit makes Fred's muscles go weak for a moment (stagger).
  If his body gets snagged more than 1.2 m away from the cart, he loses his grip. After 3 s without damage it slowly regenerates. At 0, or if the cart
  ends up upside down, Fred goes ragdoll and keeps his momentum. He respawns 3 s later.
* **Bot driving** — Each bot aims farther ahead at speed. It scores five possible lanes for traffic, hazards, distance from its preferred line and the cost of changing lanes. Bots anticipate bends, release drifts on corner exits, and save nitro for a clear run. The hallway uses an open path, longer lane holds and fewer brake inputs on the straight. Tune `look_ahead`, `skill`, `rubber_band`, `hop_chance` and `nitro_chance` on the AI node.
* **Race HUD** — Place, lap and time stay at top left. Hold Tab or LB to see the full field. Your rider's health and the ride's condition are at bottom left. The item slot and candy count are at top right. After the finish, your result stays fixed while the standings fill in as each racer crosses the line.

* **Course map** — Under the item slot, the course from above with every racer's face where they are on it. You have the gold ring, and knocked-out racers go dark. It is drawn from `Track/RacingLine` (`scripts/ui/course_map.gd`), so any new track with a racing line gets one. A sprint runs from the bottom of the map to the finish at the top.

## Goofy legs

While Fred pushes, his legs are driven by a procedural gait instead of the Run clip, so they shuffle when slow and flail when fast. Tune it on the Fred scene under the **Legs** group:

- `run_speed`: speed (m/s) where the shuffle becomes a full sprint
- `walk_stride` / `run_stride`: how far the legs swing at each end
- `cadence`: how fast steps speed up with speed
- `dumbness`: random stride sizes and the odd goose step (0 = tidy, 1 = unhinged)
- `hip_bounce`: up-and-down bob per step
- `goofy_legs`: turn it off to go back to the animated legs
- `run_hip_lift`, `run_lean`, `foot_friction`: how high he runs, how far he leans, and how much his feet catch the road

Going flat out on nitro, Fred lifts off and streams out behind the handle like a flag. The **Floating** group sets when that starts (`float_speed`), when he's fully airborne (`float_full_speed`), how high he swings up (`float_angle`), and how much gravity is cancelled (`float_lift`).

The cart has a solid handle bar collider and stiffer suspension, so it feels like a sturdy chunk of steel instead of a toy.

## Losing limbs

Fred's arms and legs come off. A hard hit straight onto a limb (a wall, the other cart, the road once he's tumbling) damages it, and big crashes pass part of their damage on to a random arm or leg. When a limb runs out of health it pops off at the joint and flops around the track on its own. Limbs heal slowly if he avoids hits for a couple of seconds.

- Lose a foot and he's a bit slower; lose a leg and he's a lot slower.
- Lose both hands and he can't push at all.
- Lose both legs and he goes face-down, hanging onto the handle by his hands while the cart drags him along the road (at about 70% speed). Lose his last hand as well and he lets go.
- When he can't get going, **HOLD R TO RESTART** appears. Hold R for most of a second to respawn with every limb back. (After the finish, a tap of R still restarts the race.)

Tune it on the Fred scene under **Limbs**: `limbs_fall_off`, `limb_health`, `limb_hit_speed` (how hard a hit has to be), `limb_hit_damage`, `limb_regen` and `crash_limb_share`.

## Brawling

Racers punch and kick automatically. When another racer's hips come within `attack_range` (1.8 m), Fred winds up and throws a punch at their head or a kick at their hips, using whichever arm or leg is on that side and still attached. A hit damages their cart, shoves them sideways, and hurts the arm or leg it lands on. Tune it on the Fred scene under **Brawling** (`auto_attack`, `attack_range`, `attack_cooldown`, `punch_damage`, `kick_damage`, `strike_limb_damage`, `strike_speed`).

When the player loses a limb, or the player tears one off someone else (directly or with an item in the last 2.5 s), the game drops into slow-mo for about a second and the camera swings round the flying limb. Lost limbs and the stumps they leave drip red for `drip_seconds` (10 s, under **Gore**). The slow-mo strength is on the RaceManager (`limb_slowmo`, `limb_slowmo_seconds`).

## Saws

Five floor saws (`scenes/props/saw.tscn`) spin just off the racing line. Touch a blade and you lose exactly one limb: the arm or leg that touched it, or a random leg if only the cart went over it. If the body itself (hips, chest or head) goes into the blade, or 30% of the time when the cart rolls over it (`split_chance`), the racer is **split down the middle**. There's a 1-second cooldown per racer. Tune it on each saw: `blade_radius`, `blade_height`, `spin_speed`, `cooldown`, `split_chance`. To move or add saws, drag them around in the `Hazards` node of `scenes/tracks/test_track.tscn`.

## Running people over and cutting them in half

**Run over:** any ride that rolls over a racer lying in the road (knocked off, not seated) crushes whatever its footprint passes over (`scripts/race/run_over.gd`, added by race_setup). An arm or leg tears off, the head pops off, and going over the middle tears them in half at the waist. Faster = more certain: under `min_speed` (2 m/s) it just bumps over them, by `sure_speed` (5 m/s) every crunch tears something off. Painkillers still save you. Your own ride never crushes you.

**Cut in half:** three ways to lose a whole section, all of them a knockout until you respawn:
- **Head** (`sever("Head")`): run over a head, or a chainsaw cane hit to the head (`saw_head_chance`, 50%).
- **Waist** (`sever("Spine1")`): the top half (head and arms) comes off as its own ragdoll and goes flying. Run over the middle, or a chainsaw cane hit to the body (`saw_waist_chance`, 35%).
- **Down the middle** (`slice_vertical(normal)`): the floor saws. The body is swapped for two frozen halves (`scripts/characters/body_slab.gd`): copies of the mesh posed as they were at the cut, with a shader throwing away the other side and drawing the open cut red. They topple apart as rigid bodies.

New sounds: `crunch` and `slice` (`tools/make_gore_sfx.py`).

Racers also turn their heads to glare at anyone within `glare_range` (3 m), and always at whoever they're hitting, even if that racer is behind them.

## Sunny Acres Dog Park

The race now takes place in a dog park (`scenes/tracks/dog_park.tscn`, built by `tools/build_dog_park.py` from the same layout as the old test track). It has a dirt path, a white picket fence, trees, benches, hydrants, giant tennis balls to smash, the saws, and a blue agility ramp.

**The dog** (`scenes/hazards/dog.tscn`, a placeholder built from boxes) hangs around the north-east corner. It chases any racer who comes within 11 m and clamps onto an ankle or arm. The player then has 2.6 s to **mash A/D** (9 left-right flips) or **boost** (drift boost or Nitro Tank) to shake it off. Too slow, and it rips that limb off and runs away with it. It won't chase the same racer again for 7 s. AI racers escape about half the time. Tune it on the Dog node: `notice_range`, `leash`, `run_speed`, `bite_time`, `wiggles_needed`, `ai_escape_chance`.

**Pill-organiser item boxes** float in four rows across the track. Each one shimmers through the rainbow under a big 3D question mark that always faces the camera (`color_cycle` sets the speed). Drive through one and the item slot (top right) spins through the icons for 2 s, then lands on a random item. Press **Q** (or Ctrl, or the X / Square pad button) to use it. You hold one item at a time. AI racers use theirs after a short pause.

| Item | What it does |
|---|---|
| Dentures | Chattering teeth fly forward, home in on the racer just ahead of you and clamp onto an arm or leg like the dog. They shake them off by mashing A/D or boosting. Otherwise the limb comes off. |
| Painkillers | A blue bubble that soaks up the next hit: a punch, kick, can, saw, dog, dentures or big crash. |
| Chainsaw Cane | 30 s of a motorised cane in your right hand. Longer reach, and every hit cuts off a limb. |
| Prosthetic Limb | Instantly reattaches every missing limb with chrome sleeves. Got all your limbs? You lob the spare leg at the nearest racer instead, in a high arc with a red ring on the floor where it'll land. |
| Nitro Tank | A 3-second rocket boost (`nitro_item_seconds` on the vehicle). |

Items live in `scripts/items/item_catalog.gd` (names and icons) and `scripts/items/item_effects.gd` (what they do, chainsaw time). The dentures are `scripts/items/dentures_projectile.gd`. Icons are drawn by `tools/make_item_icons.py`.

A second dog, **Biscuit** (black and white), guards the north-west corner. Each dog's `dog_name`, `fur_color` and `patch_color` are on its node.

## The racers

Eleven playable entries race alongside Doppel-Fred. The [concept gallery](docs/concept/cast/index.html) is the art reference for the cast. The following are some of the starting lineup.

* **Fred** pushes his shopping cart.
* **Doppel-Fred** (AI), the purple copy.
* **Gail** (`scenes/characters/gail.tscn` on `scenes/vehicles/wheelchair.tscn`): a grandma in a jet-powered wheelchair with a red cap. She punches anyone right next to her and lobs soup cans (`scenes/props/soup_can.tscn`) at racers 2 to 12 m away (`can_throw`, `throw_range`, `throw_cooldown`, `throw_damage`). A can does damage, a shove, and can hurt the arm or leg it hits. Her nitro is a big rear jet booster (stronger than a cart's, with its own engine roar).
* **Scooter Stan** (`scenes/characters/stan.tscn` on `scenes/vehicles/mobility_scooter.tscn`): a flat-capped gent on a red mobility scooter, hands on the handlebars (`sit_hands = handlebars`). Punches and kicks.
* **Gurney Gary** (`scenes/characters/gary.tscn` on `scenes/vehicles/stretcher.tscn`): lies back on a rolling hospital stretcher in a full body cast (**Look > body_cast**), propped up on his elbows to see ahead. He jousts with an IV pole in his right hand (**Brawling > iv_lance**, `lance_reach` 2 m, `lance_range` 3.2 m): longer reach, 1.3x damage and a much bigger shove than a fist. Up close he still punches and kicks.

Gail and Gary are stand-ins: Fred's mesh in a solid colour with a procedural hat or bandage, so they're plain humanoids until real models exist. They use the same active-ragdoll driver as Fred (`fred_driver.gd`) with **Seat > pose_mode** set to `sit` or `recline`, and **Look > body_color / accessory**. **Seat > can_punch / can_kick** pick their attacks. Their vehicles share the cart's physics but can't be hopped on (`can_hop` off). Both vehicle scenes are generated by `tools/build_vehicles.py`.

### Scooter Stan in Blender

[Stan's editable Blender file](docs/concept/cast/stan.blend) includes the skinned racer and an assembled scooter. The game loads the rider, shell and wheel from `assets/models/characters/stan/`. The wheels follow the four suspension nodes. The character uses the existing 28-joint rig and 10 clips. Separate vertex-colored shells keep the ragdoll pieces independent. The [concept sheet](docs/concept/cast/stan.png) shows his original design.

Blender opens on the `Scooter Seat (preview)` action, a still pose taken from the in-game ragdoll with the hands and feet settled on their contact points. It stays in the Blender file. Godot poses Stan live. Use **Show Overlays** to see the rig, or select the Armature in the Outliner. The rider has 8,204 triangles, the scooter body 2,888 and each wheel 540.

To regenerate from source, run `blender -b --factory-startup --python tools/build_stan.py` with Blender 4.5 from the repository root. The generator uses the original Fred GLB for the bind pose and animation data. It overwrites the generated GLBs and the Blender file. Save hand edits in a separate working copy first. The Godot vehicle scene and physics are built by `tools/build_vehicles.py`.

## Sound effects

The race plays `assets/audio/music/The Ringmaster's Escape.wav` from GO and fades the loop out at the finish. The title demo and character select stay music-free. Pause to adjust race music, impact effects, vehicle sounds and game cues independently.

One-shots and loops live in `assets/sfx/`. Rebuild the new cues with `python tools/make_derby_sfx.py` and NumPy. The local rider's rolling and skid sounds respond to speed, throttle, braking and surface contact.

| File | When |
|---|---|
| `grid_tick`, `grid_go` | countdown and GO |
| `scooter_motor`, `casters`, `tire_scrub` | running gear and slides |
| `drift_1`, `drift_2`, `drift_3` | drift charge tiers |
| `candy_pickup`, `item_ready`, `checkpoint` | pickup and course cues |
| `ui_move`, `ui_accept`, `ui_back` | menu navigation |
| `cutaway` | limb shot |
| `fanfare` | you cross the finish line |
| `suspension`, `metal_crumple`, `crash` | layers added as impact strength rises |
| `boost_start` | nitro kicks in (soft whoosh) |
| `boost_fred`, `boost_doppel`, `boost_gail`, `boost_gary` | each racer's own booster loop while nitro burns. Set per character with **boost_sound / boost_pitch / boost_volume_db** on the character scene. Regenerate with `tools/make_boost_sfx.py` |
| `swing`, `punch`, `kick` | brawling |
| `limb_pop` | a limb comes off |
| `saw_loop`, `saw_cut` | the floor saws |
| `dog_bark`, `dog_growl`, `dog_yelp` | dog chases, bites, gets shaken off |
| `box_pop`, `item_tick`, `item_get` | pill boxes and the item roulette |
| `chomp` | dentures |

## What's in the box

```
assets/
  models/characters/fred/fred.glb       Fred, Mixamo rig + 10 animations (from your upload)
  models/characters/fred/fred_hat.glb   His tinfoil hat (given a foil material in code)
  models/vehicles/shopping_cart.glb     The cart
  models/characters/stan/               Scooter Stan and his vehicle
  ui/portraits/                         Cast portrait atlas and Fred's victory art
  audio/music/                          Race soundtrack
docs/concept/                           Reference sheets, capsule and editable Stan source
scenes/
  ui/title.tscn                 Main scene with mode select and live AI race
  ui/character_select.tscn      Roster, stats and live 3D preview
  race/race.tscn                Three laps of the dog park
  race/slow_race.tscn           One-way sprint through the nursing home
  race/super_race.tscn          Three laps of the speedway at double speed
  race/checkpoint.tscn          Lap gate (Area3D). Index 0 = start/finish
  tracks/test_track.tscn        Greybox oval: ramps, speed bumps, crates, RacingLine path
  vehicles/shopping_cart.tscn   VehicleBody3D: cart model, 4 caster wheels, DriverAnchor, DriverShape
  characters/fred.tscn          Fred (animated + ragdoll)
  characters/stan.tscn          Stan on the shared ragdoll rig
  vehicles/mobility_scooter.tscn    Stan's scooter and suspension
  characters/fred_doppelganger.tscn  Same Fred with tint and name tag
  props/crate.tscn              Knock-over physics prop
  ui/hud.tscn                   Place, lap, time, health, portrait, messages, victory screen
scripts/
  autoload/game_manager.gd       Pause + physics layer constants (autoload "GameManager")
  vehicles/derby_vehicle.gd      Pushing, riding, health/damage, knockouts, respawn, stability
  characters/derby_driver.gd     Base class every driver character extends
  characters/fred_driver.gd      Fred's animation tree, ragdoll builder, hat/tint/name tag
  ai/racer_ai.gd                 Follows a Path3D racing line, hops on straights, unsticks itself
  camera/chase_camera.gd         Chase, knockout, limb shots and room constraints
  camera/racer_visibility.gd     Fades riders blocking the camera
  audio/rolling_audio.gd         Motors, wheel rattle and tire scrub
  race/race_manager.gd           Countdown, checkpoints, laps, positions, respawning
  race/checkpoint.gd
  ui/hud.gd                      Race status and controls
  ui/race_pause.gd               Camera, controls and audio mix
  ui/race_results.gd             Live finish order and replay options
```

### How the active ragdoll works

* `fred_driver.gd` builds 13 `PhysicalBone3D` capsules (hips, chest, head, arms, forearms, thighs,
  shins, feet) from Fred's Mixamo bones and keeps them simulating the whole race.
* A hidden **ghost** copy of Fred plays the animations. Every physics tick each body part's
  velocity is steered toward the ghost's pose (`MUSCLES` table = per-bone strength). The hips are
  hauled toward the cart's `DriverAnchor` and the forearms toward the handle, so Fred physically
  runs after the cart and his feet really hit the ground.
* `muscle` (overall strength), `hip_pull` and `grip` on `fred.tscn` set how floppy he is.
  Lower = more chaos. Hits temporarily cut strength; at 0 health the muscles switch off and the
  body keeps its momentum. Respawning copies the ghost pose back onto the body.

### Tuning knobs (all in the Inspector)

* **Cart handling** (`shopping_cart.tscn` root): push force, top speed, hop kick, ride drag/steer.
  `max_yaw_rate` caps how fast the cart can turn (steering softens with speed), `grip_assist`
  cancels sideways sliding (`ride_grip_assist` while riding, lower = more drift), `yaw_assist`
  stops spin-outs, `stability` stops tipping over. Set any of them to 0 to feel the raw physics.
* **Cart health**: damage thresholds and multipliers, regen.
* **Fred** (`fred.tscn`): `muscle`, `hip_pull`, `grip`, `snag_distance`, `stagger_recovery`,
  hat offset/scale, `ride_offset` (where he stands when riding), `run_anim_speed`, ragdoll mass.
* **Nitro** (cart): force and top-speed multipliers while boosting. **Drift**: tiers, boost lengths, grip.
* **Oomph** (`ChaseCamera`): `nitro_fov_kick`, `shake_strength`. (`RaceManager`): `wipeout_slowmo`.
* **Bots** (`racer_ai.gd`) use `skill` for top speed, `rubber_band` to adjust for the gap to the player, `look_ahead` for steering and `hop_chance` for riding on straights.
* **Race** (`RaceManager`): laps, auto-respawn delay, lane spacing, countdown.

### Physics layers

| Layer | Name | Used by |
|---|---|---|
| 1 | world | Track geometry |
| 2 | vehicles | Vehicle bodies |
| 3 | riders | Ragdoll parts |
| 4 | props | Crates and other loose objects |
| 5 | triggers | Checkpoints |

## Dropping in real assets

Export models as **.glb**, metres, facing **+Z**. Drop them in `assets/models/...` and Godot imports them.

### New characters (e.g. Gail)

1. Rig with Mixamo (or keep Mixamo bone names) and export a .glb with her animations.
2. Copy `fred.tscn`, swap the `Model` for her .glb. If her animation names differ, update
   `_setup_animations()` in a copy of `fred_driver.gd`, or extend `DerbyDriver` for a
   different vehicle (her wheelchair) with its own animation logic.
3. Point a vehicle's `driver_scene` at the new scene.

### New vehicles

Copy `shopping_cart.tscn`, swap `Visuals/Model`, move the wheels to the real wheel spots, resize
the collision boxes, and move `DriverAnchor` so the driver's hands meet the handle/handrims.

### Tracks

`test_track.tscn` is built from `CSGBox3D` nodes with collision on, so you can drag, resize and add
blocks right in the editor to prototype layouts. For a real track: import the `.glb`, use
**Mesh > Create Trimesh Static Body** on the road/wall meshes (or set the import option
"Physics > Generate" in the Advanced Import dialog), then add `checkpoint.tscn` instances under a
`Checkpoints` node in order (index 0 = start line). The gate's forward (+Z, blue arrow) is the direction
the vehicle respawns facing. Point `RaceManager.checkpoints_root` at that node.

## Playtest checks

Run these from the project root with the Godot 4.6 executable on your PATH. The first command imports the project on a fresh checkout. The smoke scene uses the real vehicle physics, race manager, HUD and audio buses. It checks controls, camera confinement, limb events, music and menu behavior. The last three commands run 60 seconds of bot driving on each course. The final arguments set the random seed and duration in seconds. Physics results can vary between runs.

```shell
godot --headless --import
godot --headless --fixed-fps 60 res://tests/derby_smoke.tscn
godot --headless --fixed-fps 60 res://tests/derby_smoke.tscn -- --bots park 47 60
godot --headless --fixed-fps 60 res://tests/derby_smoke.tscn -- --bots hall 331 60
godot --headless --fixed-fps 60 res://tests/derby_smoke.tscn -- --bots super 47 60
```

## Title screen and character select

The capsule opens on Fred leading the pack. Leave the title idle to see the AI race and the director's live camera cuts. Press Enter, Space or A to choose a mode. Move around the roster with the arrow keys, WASD or the D-pad. Drag the preview or use the right stick to inspect your racer. Confirm with Enter, Space or A.

`scripts/race/race_setup.gd` (on the race root) keeps the picked racer plus a random draw of the others (`racer_count`, default 8, out of the 12 in the scene), hands the controls to the picked racer and gives everyone else an AI.

Use B or Esc to back out of selection. Press Esc or Start to pause a race. While paused, Q returns to the title and B resumes. After the finish, use the two buttons on the result card or the controls above. To test a race directly, open `race.tscn` and press F6.


## Modes

Enter on the title screen opens **Choose your mode**:

* **Story**: coming soon (the button just wobbles).
* **Race**: character select, then the dog park (`scenes/race/race.tscn`).
* **Slow Race**: character select, then `scenes/race/slow_race.tscn`. There is no nitro tank to fire (Nitro Tank items and drift boosts still work) and everyone moves at quarter speed (`slow_race` / `slow_speed_mult` on the race root, applied through `DerbyVehicle.speed_mult`). It's a one-way sprint (`RaceManager.point_to_point`) down a 230 m nursing-home hallway, from the lounge to the dining hall, with pill boxes, laundry carts, wet-floor signs and a flickering light or two.

* **Superspeed**: character select, then `scenes/race/super_race.tscn`: three laps of the Golden Years Speedway at double the dog park's speed (`super_race` / `super_speed_mult` on the race root, applied through `DerbyVehicle.speed_mult`). Brakes and crash thresholds scale up to match, and bots look further ahead. The 590 m lap has sweeping bends, stair lifts, a jump on the right of the back straight and four saws at the edges.

The speedway and super_race.tscn are generated by `tools/build_speedway.py` (looks in `scripts/tracks/speedway_decor.gd`). To reshape the circuit, edit `CORNERS` (x, z, bend radius) and run it again. Also re-run it after changing race.tscn.

`GameManager.mode` remembers the pick and `GameManager.race_scene()` returns the matching scene. The hallway and slow_race.tscn are generated by `tools/build_nursing_home.py` (decor in `scripts/tracks/nursing_home_decor.gd`). Re-run it after changing race.tscn so Slow Race gets the same racers.


## Pause menu and settings

Esc or Start pauses. Adjust camera distance, height, field of view, shake, limb shots, wipeout slow motion and the four audio levels. Settings are saved to `user://settings.cfg`. The limb camera defaults to Sometimes, a 50% chance with at least 10 seconds between shots. Off, Rare and Always are available. Press C or B to skip a close-up. The hallway camera stays between the walls and below the hanging signs, including when chasing a flying limb. When you reverse into a wall the camera slides sideways to keep you in frame. On the park track the camera lifts over ramps as you land. A racer passing directly between you and the lens briefly fades.

## Story mode: the Sunny Acres hub (early preview)

Story on the mode menu goes to character select and then `scenes/adventure/hub.tscn`: the grounds of Sunny Acres, where you drive your racer around freely. `scripts/adventure/hub.gd` builds the whole place in code from placeholder boxes (lawn, paths, fountain, trees, ramps, the main building, balls and crates to smash) and borrows the picked racer from race.tscn.

Four doors stand round the grounds (`DOORS` in hub.gd for where, `GameManager.ADVENTURE_TRACKS` for what is behind them):

| Door | Race | Opens with |
|---|---|---|
| Dog Park (east gate) | race.tscn | open from the start |
| East Wing Hallway | slow_race.tscn | 1 bingo token |
| Cafeteria | not built yet | (2 tokens) |
| Pool Deck (west gate) | not built yet | (3 tokens) |

Drive into an open door to race. Finishing 1st earns that door's **bingo token** (once per door); Esc on the results screen, or "Back to Sunny Acres" on the pause menu, returns you to the hub outside the door you used. Tokens are saved to `user://adventure.cfg` (`GameManager.bingo_tokens`, `award_token()`, `reset_adventure()`). In the hub, R puts you back on your ride and Esc returns to the title. To add an area, add an `ADVENTURE_TRACKS` entry with its scene and a `DOORS` entry with its position.
