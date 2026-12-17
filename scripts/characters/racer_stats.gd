extends RefCounted
## Per-racer stats. Every stat is 0..1 and scales one shared baseline (the
## values below), so a racer's feel comes from here and not from whatever
## numbers happen to sit in their vehicle or character scene.
##
## Applied automatically by DerbyVehicle._ready() to whoever is riding it,
## and shown as bars on the character select screen. To tune a racer, edit
## their row in STATS; to tune what a stat does, edit apply().

## Bar order on the character select screen, with a one-line explanation.
const LABELS := [
	["Attack Power", "How much each hit hurts"],
	["Attack Speed", "How often they swing"],
	["Endurance", "How much abuse before limbs pop off"],
	["Reach", "How far away they can clobber someone"],
	["Speed", "Top speed of the ride"],
	["Handling", "How sharply it turns"],
	["Nitro", "Size and kick of the boost"],
	["Heft", "Heavier ride: tougher and harder to knock around"],
]

## Icon for each stat on the character select screen (tools/make_stat_icons.py).
static func icon_path(stat: String) -> String:
	return "res://assets/ui/stats/%s.png" % stat.to_lower().replace(" ", "_")


## 0..1 stat as the 1-10 rating shown on the character select screen.
static func rating(value: float) -> int:
	return clampi(roundi(value * 10.0), 1, 10)


## What each racer fights with, shown under "Weapon" on character select.
const WEAPONS := {
	"fred": {"name": "Fists & Boots", "desc": "A flurry of fast punches, plus the odd kick.", "icon": "res://assets/ui/weapons/fists.png"},
	"doppel": {"name": "Fists & Boots", "desc": "A flurry of fast punches, plus the odd kick.", "icon": "res://assets/ui/weapons/fists.png"},
	"gail": {"name": "Soup Cans", "desc": "Lobs homing cans at racers up to 12 m away (swerve to dodge). Slow, heavy punches up close.", "icon": "res://assets/ui/weapons/soup_cans.png"},
	"gary": {"name": "IV Pole Lance", "desc": "Couches his IV pole and skewers racers 4 m away.", "icon": "res://assets/ui/weapons/iv_lance.png"},
	"stan": {"name": "Grabby Hands", "desc": "Lunging punches and kicks, or grabs you with both hands and tries to rip a limb off.", "icon": "res://assets/ui/weapons/grab.png"},
	"wilma": {"name": "Walker Slam", "desc": "Hoists her walker overhead and brings it crashing down on whoever is in front.", "icon": "res://assets/ui/weapons/walker_slam.png"},
	"golf": {"name": "Golf Club", "desc": "Mavis swings a driver from the passenger seat. Long reach, right side only.", "icon": "res://assets/ui/weapons/golf_club.png"},
	"sid": {"name": "Handlebar Jabs", "desc": "Quick one-handed jabs. Every hit he takes wobbles the Segway.", "icon": "res://assets/ui/weapons/fists.png"},
	"clyde": {"name": "Crutch Whack", "desc": "Swings a crutch at whoever is beside or ahead. Hits a little harder than a fist and reaches further.", "icon": "res://assets/ui/weapons/crutch.png"},
	"elaine": {"name": "Power Kicks", "desc": "Kicks only, but those legs have done a million reps: every kick shoves the victim's ride across the track.", "icon": "res://assets/ui/weapons/power_kick.png"},
	"merle": {"name": "Mower Blade", "desc": "No fists. Drive into racers and the spinning blade chews their legs (and anyone lying on the ground).", "icon": "res://assets/ui/weapons/mower_blade.png"},
	"cyril": {"name": "Bike Pump", "desc": "Swings a bike pump with his right hand, jabs with his left. Fast and nimble, but a big crash sends him over the bars.", "icon": "res://assets/ui/weapons/bike_pump.png"},
}


static func weapon_for(id: String) -> Dictionary:
	return WEAPONS.get(id, {})


## Keyed by racer id (the driver scene's file name, see id_for()).
const STATS := {
	# Glass-cannon flurry: windmills fast, but his arms don't stay on long.
	"fred": {"Attack Power": 0.4, "Attack Speed": 0.9, "Endurance": 0.2, "Reach": 0.4, "Speed": 0.6, "Handling": 0.7, "Nitro": 0.4, "Heft": 0.4},
	# A faster, boostier Fred who steers worse: a chaser, not a brawler.
	"doppel": {"Attack Power": 0.5, "Attack Speed": 0.8, "Endurance": 0.3, "Reach": 0.4, "Speed": 0.7, "Handling": 0.5, "Nitro": 0.5, "Heft": 0.3},
	# Hit-and-run rocket: huge nitro, nimble chair, slow heavy-handed swings.
	"gail": {"Attack Power": 0.8, "Attack Speed": 0.2, "Endurance": 0.6, "Reach": 0.3, "Speed": 0.6, "Handling": 0.8, "Nitro": 1.0, "Heft": 0.2},
	# Jouster: skewers from 4 m and the cast soaks hits, but turns like a fridge.
	"gary": {"Attack Power": 0.6, "Attack Speed": 0.3, "Endurance": 0.8, "Reach": 1.0, "Speed": 0.6, "Handling": 0.3, "Nitro": 0.3, "Heft": 0.4},
	# Slow bruiser: big lunging swings and kicks punish anyone driving past.
	"stan": {"Attack Power": 0.7, "Attack Speed": 0.5, "Endurance": 0.5, "Reach": 0.8, "Speed": 0.3, "Handling": 0.6, "Nitro": 0.3, "Heft": 0.7},
	# Wilma, on foot: slow shuffling and a slow, crushing slam that reaches past the frame.
	"wilma": {"Attack Power": 0.85, "Attack Speed": 0.3, "Endurance": 0.6, "Reach": 0.7, "Speed": 0.35, "Handling": 0.8, "Nitro": 0.4, "Heft": 0.8},
	# Two-seater kept honest: slow, turns badly, and only Mavis fights.
	# Attack stats are Mavis's (golf_cart.gd applies them to the passenger).
	"golf": {"Attack Power": 0.5, "Attack Speed": 0.25, "Endurance": 0.5, "Reach": 0.8, "Speed": 0.45, "Handling": 0.15, "Nitro": 0.4, "Heft": 0.6},
	# Quick and nimble, but made of glass: hits topple him.
	"sid": {"Attack Power": 0.3, "Attack Speed": 0.7, "Endurance": 0.3, "Reach": 0.3, "Speed": 0.8, "Handling": 0.9, "Nitro": 0.5, "Heft": 0.2},
	# Crutches: slow vaulting, hits a touch harder than most, very hard to break.
	"clyde": {"Attack Power": 0.65, "Attack Speed": 0.45, "Endurance": 0.95, "Reach": 0.7, "Speed": 0.4, "Handling": 0.6, "Nitro": 0.4, "Heft": 0.6},
	# Elliptical: kicks like a mule, steady, middling everywhere else.
	"elaine": {"Attack Power": 0.85, "Attack Speed": 0.45, "Endurance": 0.55, "Reach": 0.5, "Speed": 0.55, "Handling": 0.5, "Nitro": 0.45, "Heft": 0.5},
	# Ride-on mower: a heavy, slow tank. Attack Speed is how fast the blade bites.
	"merle": {"Attack Power": 0.6, "Attack Speed": 0.6, "Endurance": 0.6, "Reach": 0.3, "Speed": 0.4, "Handling": 0.35, "Nitro": 0.35, "Heft": 1.0},
	# Bicycle: fastest and sharpest on the grid, but light and fragile.
	"cyril": {"Attack Power": 0.35, "Attack Speed": 0.65, "Endurance": 0.25, "Reach": 0.55, "Speed": 0.95, "Handling": 0.85, "Nitro": 0.5, "Heft": 0.1},
}

## Extra per-racer tweaks that aren't a bar.
const QUIRKS := {
	# Throws his whole scooter into every swing, and kicks as much as he punches.
	"stan": {"lunge_mult": 1.3, "kick_chance": 0.55, "can_grab": true},
	# Mostly punches; kicks are a surprise.
	"fred": {"kick_chance": 0.35},
	"doppel": {"kick_chance": 0.35},
	# Mavis's club reaches past her fist (but not as far as Gary's IV pole),
	# she only swings out of her own (right) side, and a club swing doesn't
	# shove the cart about under Carl.
	"golf": {"strike_reach": 0.55, "strike_side_only": "Right", "lunge_mult": 0.3},
	# Elaine only kicks, and those kicks send rides flying.
	"elaine": {"kick_mult": 1.25, "kick_shove": 2.4},
	# The pump reaches past his fist.
	"cyril": {"strike_reach": 0.4, "lunge_mult": 0.5},
}

## Shared baselines that the stats scale.
const BASE := {
	"attack_cooldown": 1.3, "strike_time": 0.3, "throw_cooldown": 2.2,
	"limb_health": 100.0, "limb_hit_speed": 3.5, "limb_regen": 6.0,
	"attack_range": 1.8, "lance_range": 3.2, "strike_lunge": 1.6,
	"top_speed_kmh": 24.0, "max_engine_force": 260.0,
	"max_steer_angle": 0.5, "steer_speed": 3.0, "max_yaw_rate": 1.6,
	"grip_assist": 5.0, "ride_grip_assist": 2.5, "yaw_assist": 20.0,
	"nitro_capacity": 100.0, "nitro_regen": 7.0,
	"mass": 70.0, "max_health": 100.0, "stability": 9.0,
	"punch_damage": 17.0, "kick_damage": 22.0, "strike_limb_damage": 35.0,
	"throw_damage": 12.0, "grab_damage": 70.0,
}

const DRIVER_IDS := {
	"fred": "fred", "fred_doppelganger": "doppel",
	"gail": "gail", "gary": "gary", "stan": "stan",
	"walker_wilma": "wilma", "golf_carl": "golf", "segway_sid": "sid",
	"crutches_clyde": "clyde", "elliptical_elaine": "elaine", "mower_merle": "merle", "bike_cyril": "cyril",
}


## Racer id for a driver node (from its scene file), "" if unknown.
static func id_for(driver: Node) -> String:
	if driver == null:
		return ""
	return DRIVER_IDS.get(driver.scene_file_path.get_file().get_basename(), "")


static func stats_for(id: String) -> Dictionary:
	return STATS.get(id, {})


## Stat 0..1 -> multiplier between lo (stat 0) and hi (stat 1).
static func _m(s: Dictionary, stat: String, lo: float, hi: float) -> float:
	return lerpf(lo, hi, float(s.get(stat, 0.5)))


## Set the vehicle's and its rider's tunables from the rider's stats.
static func apply(vehicle: Node, driver: Node) -> void:
	var id := id_for(driver)
	if id == "" or not STATS.has(id):
		return
	apply_rider(driver, id)
	var s: Dictionary = STATS[id]

	# --- Vehicle -----------------------------------------------------------
	vehicle.top_speed_kmh = BASE.top_speed_kmh * _m(s, "Speed", 0.85, 1.2)
	vehicle.max_engine_force = BASE.max_engine_force * _m(s, "Speed", 0.85, 1.25)

	vehicle.max_steer_angle = BASE.max_steer_angle * _m(s, "Handling", 0.75, 1.3)
	vehicle.steer_speed = BASE.steer_speed * _m(s, "Handling", 0.7, 1.5)
	vehicle.max_yaw_rate = BASE.max_yaw_rate * _m(s, "Handling", 0.7, 1.45)
	var grip := _m(s, "Handling", 0.7, 1.4)
	vehicle.grip_assist = BASE.grip_assist * grip
	vehicle.ride_grip_assist = BASE.ride_grip_assist * grip
	vehicle.yaw_assist = BASE.yaw_assist * grip
	vehicle.turn_in_seconds = _m(s, "Heft", 0.105, 0.25)
	# The stance of the wheels matters as well as the driver's stats.
	match id:
		"fred", "doppel":
			vehicle.drift_grip = 0.23
			vehicle.drift_spin = 1.85
		"gail", "sid", "cyril":
			vehicle.drift_grip = 0.42
			vehicle.drift_spin = 1.46
		"stan", "merle", "golf":
			vehicle.grip_assist *= 1.22
			vehicle.drift_grip = 0.53
			vehicle.drift_spin = 1.38
		"gary":
			vehicle.grip_assist *= 0.78
			vehicle.drift_spin = 1.32

	vehicle.nitro_capacity = BASE.nitro_capacity * _m(s, "Nitro", 0.6, 1.5)
	vehicle.nitro_regen = BASE.nitro_regen * _m(s, "Nitro", 0.7, 1.5)
	vehicle.nitro_force_mult = _m(s, "Nitro", 2.0, 3.0)
	vehicle.nitro_top_speed_mult = _m(s, "Nitro", 1.5, 1.9)

	vehicle.mass = BASE.mass * _m(s, "Heft", 0.8, 1.35)
	vehicle.max_health = BASE.max_health * _m(s, "Heft", 0.75, 1.4)
	vehicle.stability = BASE.stability * _m(s, "Heft", 0.8, 1.3)


## Set a rider's fighting tunables from racer id's stats. Also used for
## passengers (Mavis), who share their ride's row.
static func apply_rider(driver: Node, id: String) -> void:
	if not STATS.has(id):
		return
	var s: Dictionary = STATS[id]
	var q: Dictionary = QUIRKS.get(id, {})

	var atk := _m(s, "Attack Speed", 1.5, 0.55) # lower = faster
	driver.attack_cooldown = BASE.attack_cooldown * atk
	driver.strike_time = BASE.strike_time * _m(s, "Attack Speed", 1.15, 0.8)
	driver.throw_cooldown = BASE.throw_cooldown * _m(s, "Attack Speed", 1.3, 0.8)

	driver.limb_health = BASE.limb_health * _m(s, "Endurance", 0.55, 1.5)
	driver.limb_hit_speed = BASE.limb_hit_speed * _m(s, "Endurance", 0.85, 1.2)
	driver.limb_regen = BASE.limb_regen * _m(s, "Endurance", 0.7, 1.4)

	driver.attack_range = BASE.attack_range * _m(s, "Reach", 0.85, 1.35)
	driver.lance_range = BASE.lance_range * _m(s, "Reach", 0.9, 1.25)
	driver.strike_lunge = BASE.strike_lunge * _m(s, "Reach", 0.7, 1.6) * float(q.get("lunge_mult", 1.0))
	driver.strike_reach = _m(s, "Reach", 0.1, 0.35)

	var hit := _m(s, "Attack Power", 0.7, 1.4)
	driver.punch_damage = BASE.punch_damage * hit
	driver.kick_damage = BASE.kick_damage * hit
	driver.strike_limb_damage = BASE.strike_limb_damage * hit
	driver.throw_damage = BASE.throw_damage * hit
	driver.grab_damage = BASE.grab_damage * hit

	if q.has("kick_chance"):
		driver.kick_chance = q.kick_chance
	if q.has("kick_mult"):
		driver.kick_damage *= q.kick_mult
	if q.has("kick_shove") and "kick_shove" in driver:
		driver.kick_shove = q.kick_shove
	if q.has("can_grab"):
		driver.can_grab = q.can_grab
	if q.has("strike_reach"):
		driver.strike_reach = q.strike_reach
	if q.has("strike_side_only") and "strike_side_only" in driver:
		driver.strike_side_only = q.strike_side_only
	if driver.has_method("_reset_limbs"):
		driver._reset_limbs() # limb_health changed
