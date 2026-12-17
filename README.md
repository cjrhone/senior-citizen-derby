# Senior Citizen Derby

3D ragdoll racing, built with **Godot 4.6** (Jolt physics). Fred, in his tinfoil hat, sprints
behind a shopping cart around a test track against his evil twin, Doppel-Fred. Fred is an
**active ragdoll**: his body is always physics, with "muscles" chasing his run animation, so he
wobbles, stumbles and flops. Hit things hard enough and his muscles give out completely.

Open the folder in Godot (Project Manager > Import > pick `project.godot`) and press **F5**.

## Controls

| Action | Keyboard | Gamepad |
|---|---|---|
| Push (run) | W / Up | Right trigger |
| Brake / reverse (hops off if riding) | S / Down | Left trigger |
| Steer | A, D / Left, Right | Left stick |
| Drift (hold while steering) | Shift | RB / R1 |
| Hop on / off the cart (coast) | Space | A / Cross |
| Bail out (launch Fred) | E | Y / Triangle |
| Respawn at last checkpoint: hold (tap after the finish to race again) | R (hold) | Back / Select |
| Cycle camera | C | B / Circle |
| Pause | Esc | Start |
| Fullscreen on/off (starts fullscreen) | F11 or Alt+Enter | |

Rebind in **Project > Project Settings > Input Map**. Scripts only use the action names.

## How it plays

* **Drift:** hold Shift while steering at speed to slide through a corner. Sparks fly off the back
  wheels and grow the longer you hold it: white, then yellow (0.6 s), orange (1.4 s) and blue (2.3 s),
  with a tick at each step. Let go of Shift to cash it in for a boost of 1.0 / 1.8 / 2.8 s. Every boost starts with an instant shove (`boost_kick`). Hit a wall or
  get airborne and the drift is lost. The bar under the hips bar shows the charge, then the boost burning.
  Tune it in the vehicle's **Drift** group (`drift_tiers`, `drift_boosts`, `drift_grip`, `drift_spin`).
* **Nitro:** no longer always on. It's the **Nitro Tank** item from the pill boxes: a 3 s rocket boost
  (2.4x push, 70% higher top speed, flames, wider camera). Boosting into a wall = guaranteed wipeout.
  Slow Race only removes the old always-on booster: Nitro Tanks and drift boosts still work there, scaled down with everything else.
* **Pushing:** Fred runs behind the cart (top speed `top_speed_kmh`, 24 km/h). His push-run
  animation speeds up with the cart and leans into turns.
* **Riding:** press Space at speed and Fred hops onto the back of the cart for a little kick and a
  long coast. You can't accelerate while riding, steering is softer, and crashes hurt 1.5x more.
* **Health ("Fred's hips"):** wall hits, hard landings and bumps (including the speed bumps and the
  other cart) take health, and every hit makes Fred's muscles go weak for a moment (stagger).
  If his body gets snagged more than 1.2 m away from the cart, he loses his grip. After 3 s without damage it slowly regenerates. At 0, or if the cart
  ends up upside down, Fred goes ragdoll and keeps his momentum. He respawns 3 s later.
* **Doppel-Fred:** an AI racer (purple tint, name tag) following the `RacingLine` path in the
  track. Tune him with `skill` and `hop_chance` on `Rival/AI` in `race.tscn`.
* **Race:** 3-2-1 countdown, 3 laps, 4 checkpoints, live position. Fred's portrait sits in the
  corner (flashes red when hurt, greys out when knocked out). Win and you get the victory screen
  with his victory portrait.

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

Five racers line up now. The HUD lists everyone's place top-left (you're the yellow line with the `>`), and your own place is shown big beside the portrait bottom-left.

* **Fred** (you) pushes his shopping cart.
* **Doppel-Fred** (AI), the purple copy.
* **Gail** (AI, `scenes/characters/gail.tscn` on `scenes/vehicles/wheelchair.tscn`): a grandma in a jet-powered wheelchair with a red cap. She punches anyone right next to her and lobs soup cans (`scenes/props/soup_can.tscn`) at racers 2 to 12 m away (`can_throw`, `throw_range`, `throw_cooldown`, `throw_damage`). A can does damage, a shove, and can hurt the arm or leg it hits. Her nitro is a big rear jet booster (stronger than a cart's, with its own engine roar).
* **Scooter Stan** (AI, `scenes/characters/stan.tscn` on `scenes/vehicles/mobility_scooter.tscn`): a flat-capped gent on a red mobility scooter, hands on the handlebars (`sit_hands = handlebars`). Punches and kicks.
* **Gurney Gary** (AI, `scenes/characters/gary.tscn` on `scenes/vehicles/stretcher.tscn`): lies back on a rolling hospital stretcher in a full body cast (**Look > body_cast**), propped up on his elbows to see ahead. He jousts with an IV pole in his right hand (**Brawling > iv_lance**, `lance_reach` 2 m, `lance_range` 3.2 m): longer reach, 1.3x damage and a much bigger shove than a fist. Up close he still punches and kicks.

Gail and Gary are stand-ins: Fred's mesh in a solid colour with a procedural hat or bandage, so they're plain humanoids until real models exist. They use the same active-ragdoll driver as Fred (`fred_driver.gd`) with **Seat > pose_mode** set to `sit` or `recline`, and **Look > body_color / accessory**. **Seat > can_punch / can_kick** pick their attacks. Their vehicles share the cart's physics but can't be hopped on (`can_hop` off). Both vehicle scenes are generated by `tools/build_vehicles.py`.

## Sound effects

Placeholder sounds (generated, all `.wav`) live in `assets/sfx/` and play through `scripts/audio/sfx.gd` (`Sfx.play("punch", position)`). To swap in better ones, just replace the file with the same name:

| File | When |
|---|---|
| `beep`, `beep_go` | countdown and GO |
| `fanfare` | you cross the finish line |
| `crash` | hard hits and landings |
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
  ui/portraits/                         fred_portrait.png (HUD), fred_victory.png (win screen)
  textures/ materials/ audio/ fonts/    Empty, ready for more
docs/concept/                           Reference art (fred_ref, gail_concept). Godot ignores this folder.
scenes/
  race/race.tscn                Main scene: track, Player cart, Rival cart + AI, camera, race logic, HUD
  race/checkpoint.tscn          Lap gate (Area3D). Index 0 = start/finish
  tracks/test_track.tscn        Greybox oval: ramps, speed bumps, crates, RacingLine path
  vehicles/shopping_cart.tscn   VehicleBody3D: cart model, 4 caster wheels, DriverAnchor, DriverShape
  characters/fred.tscn          Fred (animated + ragdoll)
  characters/fred_doppelganger.tscn  Same Fred with tint and name tag
  props/crate.tscn              Knock-over physics prop
  ui/hud.tscn                   Place, lap, time, health, portrait, messages, victory screen
scripts/
  autoload/game_manager.gd       Pause + physics layer constants (autoload "GameManager")
  vehicles/derby_vehicle.gd      Pushing, riding, health/damage, knockouts, respawn, stability
  characters/derby_driver.gd     Base class every driver character extends
  characters/fred_driver.gd      Fred's animation tree, ragdoll builder, hat/tint/name tag
  ai/racer_ai.gd                 Follows a Path3D racing line, hops on straights, unsticks itself
  camera/chase_camera.gd         Chase cam; follows the ragdoll after a knockout
  race/race_manager.gd           Countdown, checkpoints, laps, positions, respawning
  race/checkpoint.gd
  ui/hud.gd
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
* **Doppel-Fred AI**: `skill` (0.95 = slightly slower than you), `rubber_band` (speeds him up
  when he's behind you and slows him when he's ahead, so races stay close), `look_ahead`, `hop_chance`.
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

### Audio / UI

Sound effects are in `assets/sfx/` (see "Sound effects" above). Put `.ogg` music in `assets/audio/music`.

## Suggested next steps

* Real models for Gail and Gary.
* Music, grunts on hits, cart rattle tied to speed, a main menu and character select.
* A real track to replace the greybox.
* Split-screen.

## Title screen and character select

The game starts at `scenes/ui/title.tscn`: an endless all-AI race round the dog park (race.tscn in demo mode) filmed by `scripts/camera/director_camera.gd`, which cuts between chase, face, side, wheel, orbit, trackside, tower, drone and wide park shots, swaps racers every cut, and jumps to a slow-mo close-up when someone wipes out or loses a limb. Shot lengths and how often each shot comes up are exports on the camera.

Enter / Space / (A) goes to `scenes/ui/character_select.tscn`, where A/D flips between the racers in `GameManager.ROSTER` (Fred, Gail, Gurney Gary), each shown as a turning 3D preview. To add a racer, add a ROSTER entry and a matching vehicle node in race.tscn. `scripts/race/race_setup.gd` (on the race root) keeps the picked racer plus a random draw of the others (`racer_count`, default 8, out of the 12 in the scene), hands the controls to the picked racer and gives everyone else an AI. Racers without portrait art get a HUD portrait snapped from their preview.

In a race: Esc pauses (Q while paused returns to the title), and after the finish R races again or Esc picks another racer. To test a race directly, run race.tscn with F6 (you play as the last pick, Fred by default).


## Modes

Enter on the title screen opens **Choose your mode**:

* **Story**: coming soon (the button just wobbles).
* **Race**: character select, then the dog park (`scenes/race/race.tscn`).
* **Slow Race**: character select, then `scenes/race/slow_race.tscn`. The always-on booster is gone (Nitro Tanks and drift boosts still work) and everyone moves at quarter speed (`slow_race` / `slow_speed_mult` on the race root, applied through `DerbyVehicle.speed_mult`). It's a one-way sprint (`RaceManager.point_to_point`) down a 230 m nursing-home hallway, from the lounge to the dining hall, with pill boxes, laundry carts, wet-floor signs and a flickering light or two.

`GameManager.mode` remembers the pick and `GameManager.race_scene()` returns the matching scene. The hallway and slow_race.tscn are generated by `tools/build_nursing_home.py` (decor in `scripts/tracks/nursing_home_decor.gd`). Re-run it after changing race.tscn so Slow Race gets the same racers.


## Pause menu and settings

Esc pauses. The pause menu has camera distance, camera height, field of view, screen shake, **Limb killcam** (Off / Rare / Sometimes / Always) and **Wipeout slow-mo**, plus Resume, Reset to defaults and Quit to title. Settings are saved to `user://settings.cfg` (`GameManager.settings`, `setting()`, `set_setting()`). The killcam now defaults to Sometimes: a 50% chance per limb, at most once every 10 s (Rare is 25% and 20 s; see `GameManager.KILLCAM_LEVELS`).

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
