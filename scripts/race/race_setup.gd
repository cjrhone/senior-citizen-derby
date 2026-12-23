extends Node3D
## Root of race.tscn. Before anything starts it picks who races (the
## player plus a random set of the other racers in the scene), hands the
## controls to the racer picked on the character select screen and gives
## everyone else an AI. In demo mode (the title screen) everyone is AI and
## the HUD and chase camera are removed.

const RACER_AI := preload("res://scripts/ai/racer_ai.gd")
const CANDY_SPAWNER := preload("res://scripts/race/candy_spawner.gd")
const RUN_OVER := preload("res://scripts/race/run_over.gd")

## Set by the title screen before adding this scene.
@export var demo := false
## Slow Race: everyone at quarter speed, including boosts.
@export var slow_race := false
@export var slow_speed_mult := 0.25
## Superspeed: everyone at double speed, including boosts.
@export var super_race := false
@export var super_speed_mult := 2.0
## How many racers line up each race. The scene holds the whole roster; the
## player always races and the rest of the field is drawn at random.
@export var racer_count := 8


func _enter_tree() -> void:
	# Runs before any child's _ready, so the RaceManager, camera and HUD
	# all see the right player.
	var manager := get_node("RaceManager") as RaceManager
	var pick: Dictionary = GameManager.character()
	var hero := get_node_or_null(NodePath(pick["node"])) as DerbyVehicle
	if hero == null:
		hero = manager.player
	_pick_field(hero)
	for child in get_children():
		var v := child as DerbyVehicle
		if v == null:
			continue
		var ai := v.get_node_or_null("AI")
		if v == hero and not demo:
			v.player_controlled = true
			if ai:
				v.remove_child(ai)
				ai.free()
		else:
			v.player_controlled = false
			if ai == null:
				ai = RACER_AI.new()
				ai.name = "AI"
				ai.racing_line = get_node("Track/RacingLine")
				v.add_child(ai)
	if slow_race:
		for child in get_children():
			var v := child as DerbyVehicle
			if v:
				# No nitro tank here; Nitro items and drift boosts still
				# work (scaled down with everything else via speed_mult).
				v.nitro_tank_enabled = false
				v.speed_mult = slow_speed_mult
	if super_race:
		_supercharge()
	manager.player = hero
	manager.demo = demo
	# Candy (+1% speed each) lined up along whatever track this is.
	var line := get_node_or_null("Track/RacingLine") as Path3D
	if line and get_node_or_null("Candy") == null:
		var candy := CANDY_SPAWNER.new()
		candy.name = "Candy"
		candy.racing_line = line
		if super_race:
			candy.run_spacing *= super_speed_mult # same wait between runs
		add_child(candy)
	# Rides crush anyone lying in the road.
	if get_node_or_null("RunOver") == null:
		var run_over := RUN_OVER.new()
		run_over.name = "RunOver"
		add_child(run_over)
	var cam := get_node_or_null("ChaseCamera")
	var hud := get_node_or_null("HUD")
	if demo:
		for n in [cam, hud]:
			if n:
				remove_child(n)
				n.free()
	else:
		if cam:
			cam.vehicle = hero
			if super_race:
				cam.follow_speed *= 1.5 # don't let them leave the camera behind
			var decor := get_node_or_null("Track/Decor") as Node3D
			if decor and decor.has_method("camera_volume"):
				cam.confine_to(decor, decor.camera_volume())
		if hud:
			hud.character_id = pick["id"]


## Double speed for everyone. Crashes also happen at double speed, so it
## takes a proportionally bigger knock to hurt; brakes bite harder and bots
## look further up the road.
func _supercharge() -> void:
	for child in get_children():
		var v := child as DerbyVehicle
		if v == null:
			continue
		v.speed_mult = super_speed_mult
		v.max_brake *= super_speed_mult
		v.impact_threshold *= super_speed_mult
		v.impact_damage /= super_speed_mult
		var ai := v.get_node_or_null("AI") as RacerAI
		if ai:
			ai.look_ahead *= 1.6
			ai.traffic_range *= super_speed_mult


## Keep the hero plus a random draw of the others, up to racer_count, and
## drop the rest before they join the "racers" group.
func _pick_field(hero: DerbyVehicle) -> void:
	var others: Array[DerbyVehicle] = []
	for child in get_children():
		var v := child as DerbyVehicle
		if v and v != hero:
			others.append(v)
	others.shuffle()
	var keep := maxi(racer_count - 1, 0)
	for i in range(keep, others.size()):
		remove_child(others[i])
		others[i].free()
