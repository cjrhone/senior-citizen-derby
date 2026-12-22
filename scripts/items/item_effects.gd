class_name ItemEffects
extends RefCounted
## What each power-up does when its holder uses it (DerbyVehicle.use_item).

const DENTURES := preload("res://scripts/items/dentures_projectile.gd")
const LEG := preload("res://scripts/items/prosthetic_projectile.gd")

## How long the Chainsaw Cane lasts (s).
const CHAINSAW_SECONDS := 30.0


## Returns false if the item can't do anything right now (so it is kept).
static func use(v: DerbyVehicle, id: String) -> bool:
	var d := v.rider as FredDriver
	if d == null:
		return false
	match id:
		"dentures":
			_fire_dentures(v, d)
		"painkillers":
			d.give_shield()
			Sfx.play("item_get", v.global_position, 0.0, 0.0)
		"chainsaw_cane":
			_fighter(v, d).give_chainsaw(CHAINSAW_SECONDS)
		"prosthetic":
			if d.fit_prosthetics():
				Sfx.play("item_get", v.global_position, 2.0, 0.0)
			else:
				# Nothing missing: lob the spare leg at someone instead.
				_throw_leg(v, d)
				_announce(v, "prosthetic_throw")
				return true
		"nitro":
			if not v.nitro_enabled:
				return false # Slow Race: no boosters
			v.add_boost(v.nitro_item_seconds)
		_:
			return false
	_announce(v, id)
	return true


## Who gets attack items: the ride's fighter (Mavis on the golf cart), else the driver.
static func _fighter(v: DerbyVehicle, d: FredDriver) -> FredDriver:
	var f := v.fighter() as FredDriver
	return f if f else d


static func _announce(v: DerbyVehicle, id: String) -> void:
	var rm := v.get_tree().get_first_node_in_group("race_manager")
	if rm == null:
		return
	var name: String = ItemCatalog.get_item(id).get("name", id)
	if v.player_controlled:
		var lines := {
			"dentures": "Chompers away!",
			"painkillers": "Feeling no pain!",
			"chainsaw_cane": "CHAINSAW CANE! (30 s)",
			"prosthetic": "Good as new(ish)!",
			"prosthetic_throw": "Spare leg, incoming!",
			"nitro": "NITRO!",
		}
		rm.message.emit(lines.get(id, name))
	elif id == "dentures" or id == "prosthetic_throw":
		var what := "a spare leg" if id == "prosthetic_throw" else name
		rm.message.emit("%s used %s!" % [v.racer_name, what])


## Who the dentures go after: the racer just ahead in the standings, or
## (for the leader) whoever is closest in front.
static func _pick_target(v: DerbyVehicle) -> DerbyVehicle:
	var rm := v.get_tree().get_first_node_in_group("race_manager") as RaceManager
	if rm:
		var order := rm.get_standings()
		for i in order.size():
			if order[i].vehicle == v and i > 0:
				var ahead: DerbyVehicle = order[i - 1].vehicle
				if ahead.has_rider() and not order[i - 1].finished:
					return ahead
	var best: DerbyVehicle
	var best_score := INF
	for other in v.get_tree().get_nodes_in_group("racers"):
		if other == v or not other.has_rider():
			continue
		var to: Vector3 = other.global_position - v.global_position
		var ahead_by := to.dot(v.global_basis.z)
		var score := to.length() - ahead_by * 0.5
		if score < best_score:
			best = other
			best_score = score
	return best


static func _fire_dentures(v: DerbyVehicle, d: FredDriver) -> void:
	var proj: Node3D = DENTURES.new()
	var parent := v.get_tree().current_scene if v.get_tree().current_scene else v.get_tree().root
	parent.add_child(proj)
	proj.global_position = v.global_position + v.global_basis.z * 1.0 + Vector3.UP * 0.4
	proj.launch(v, d, _pick_target(v))
	Sfx.play("swing", v.global_position, 0.0, 0.1)


static func _scene_root(v: Node) -> Node:
	return v.get_tree().current_scene if v.get_tree().current_scene else v.get_tree().root


## The nearest racer with a rider, in any direction (null if nobody's close).
static func _nearest(v: DerbyVehicle, max_range := 25.0) -> DerbyVehicle:
	var best: DerbyVehicle
	var best_d := max_range
	for other in v.get_tree().get_nodes_in_group("racers"):
		if other == v or not other.has_rider():
			continue
		var dist: float = other.global_position.distance_to(v.global_position)
		if dist < best_d:
			best = other
			best_d = dist
	return best


static func _throw_leg(v: DerbyVehicle, d: FredDriver) -> void:
	var leg: Node3D = LEG.new()
	_scene_root(v).add_child(leg)
	var hand: Node3D = d.bones.get("RightForeArm", d.get_focus_body())
	leg.global_position = hand.global_position + Vector3.UP * 0.4
	leg.launch(v, d, _nearest(v))
	Sfx.play("swing", v.global_position, 0.0, 0.1)
