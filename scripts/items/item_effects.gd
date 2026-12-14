class_name ItemEffects
extends RefCounted
## What each power-up does when its holder uses it (DerbyVehicle.use_item).

const DENTURES := preload("res://scripts/items/dentures_projectile.gd")
const LEG := preload("res://scripts/items/prosthetic_projectile.gd")
const AIRHORN := preload("res://scripts/items/airhorn_charge.gd")

## How long the Chainsaw Cane lasts (s).
const CHAINSAW_SECONDS := 30.0
## Airborne: blast radius (m) and how hard people get launched.
const BLAST_RADIUS := 4.5
const BLAST_SPEED := 15.0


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
		"prune_juice":
			_fighter(v, d).give_power_hit()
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
		"airborne":
			var charge: Node3D = AIRHORN.new()
			charge.setup(v, d, BLAST_RADIUS)
			_scene_root(v).add_child(charge)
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
			"prune_juice": "Prune power! Double attack speed (12 s)",
			"chainsaw_cane": "CHAINSAW CANE! (30 s)",
			"prosthetic": "Good as new(ish)!",
			"prosthetic_throw": "Spare leg, incoming!",
			"airborne": "AIRHORN! Get clear!",
			"nitro": "NITRO!",
		}
		rm.message.emit(lines.get(id, name))
	elif id == "dentures" or id == "airborne" or id == "prosthetic_throw":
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


## The air horn goes off (after AirhornCharge's wind-up).
static func blast(v: DerbyVehicle, d: FredDriver, radius := BLAST_RADIUS) -> void:
	var at := v.global_position
	Sfx.play("crash", at, 8.0, 0.0)
	Sfx.play("boost_start", at, 6.0, 0.0)
	_blast_fx(v, at, radius)
	for other in v.get_tree().get_nodes_in_group("racers"):
		var o := other as DerbyVehicle
		if o == v or not o.has_rider():
			continue
		var to := o.global_position - at
		var dist := to.length()
		if dist > radius:
			continue
		var od := o.rider as FredDriver
		if od:
			od.note_hit_by(d)
			if od.absorb_hit():
				continue
		to.y = 0.0
		var dir := to.normalized() if to.length() > 0.1 else -v.global_basis.z
		var power := lerpf(1.0, 0.55, dist / radius)
		var launch := (dir * BLAST_SPEED + Vector3.UP * BLAST_SPEED * 0.6) * power
		o.apply_central_impulse(launch * o.mass * 0.6)
		o.eject("blast", launch)


static func _blast_fx(v: DerbyVehicle, at: Vector3, radius: float) -> void:
	var parent := v.get_tree().current_scene if v.get_tree().current_scene else v.get_tree().root
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	mi.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.6, 0.9, 1.0, 0.45)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	parent.add_child(mi)
	mi.global_position = at + Vector3.UP * 0.5
	mi.scale = Vector3.ONE * 0.3
	var tw := mi.create_tween().set_parallel()
	tw.tween_property(mi, "scale", Vector3.ONE * radius, 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.45)
	tw.chain().tween_callback(mi.queue_free)
