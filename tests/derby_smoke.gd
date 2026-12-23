extends Node
## godot --headless --fixed-fps 60 res://tests/derby_smoke.tscn
## Append -- --bots park 47 60 or -- --bots hall 331 60 (or super 47 60) for a timed field test.
var _failed := 0
var _checks := 0


func _ready() -> void:
	await get_tree().process_frame
	var args := OS.get_cmdline_user_args()
	seed(47)
	GameManager.settings = GameManager.SETTING_DEFAULTS.duplicate()
	GameManager.settings_changed.emit()
	if args.size() == 4 and args[0] == "--bots":
		await _field_test(args[1], int(args[2]), int(args[3]))
	else:
		await _handling()
		await _race()
		await _superspeed()
		await _menu()
	print("Derby checks %d, failures %d" % [_checks, _failed])
	get_tree().quit(1 if _failed else 0)


func _check(ok: bool, description: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		push_error(description)


func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _mount(scene: Node) -> void:
	# Race effects and projectiles attach to current_scene, just as they do
	# in normal play. Free those with their world between checks.
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene


func _dispose(scene: Node) -> void:
	get_tree().current_scene = self
	scene.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame


func _handling() -> void:
	var track := Node3D.new()
	var ground := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	collider.shape = WorldBoundaryShape3D.new()
	ground.add_child(collider)
	track.add_child(ground)
	var cart := load("res://scenes/vehicles/shopping_cart.tscn").instantiate() as DerbyVehicle
	cart.driver_scene = load("res://scenes/characters/fred.tscn")
	cart.player_controlled = true
	cart.position.y = 0.45
	track.add_child(cart)
	_mount(track)
	cart.respawn_at(cart.global_transform)
	await _ticks(60)
	Input.action_press("accelerate")
	await _ticks(115)
	_check(cart.forward_speed() > 5.0, "Cart failed to reach cruising speed")
	var health := cart.health
	cart.add_boost(0.7)
	await _ticks(8)
	_check(is_equal_approx(cart.health, health), "Boost kick counted as a crash")
	Input.action_press("brake")
	await _ticks(3)
	_check(cart.engine_force == 0.0 and cart.brake > 0.0, "Brakes must win over gas and boost")
	await _ticks(85)
	_check(absf(cart.forward_speed()) < 0.30, "Holding both pedals should keep the cart stopped")
	Input.action_release("accelerate")
	await _ticks(6)
	_check(cart.engine_force == 0.0, "Reverse engaged too early")
	await _ticks(138)
	var reverse := -cart.forward_speed() * 3.6
	_check(reverse > 3.0 and reverse <= cart.reverse_kmh + 0.5, "Reverse speed was %.1f km/h" % reverse)
	Input.action_release("brake")
	Input.action_press("accelerate")
	await _ticks(120)
	Input.action_press("nitro")
	Input.action_press("steer_left")
	await _ticks(10)
	Input.action_release("steer_left")
	await _ticks(150)
	Input.action_release("nitro")
	await _ticks(4)
	_check(not cart.drifting and cart.boost_time == 0.0, "Straight driving charged a drift")
	Input.action_press("nitro")
	Input.action_press("steer_right", 0.46)
	await _ticks(46)
	_check(cart.drift_tier() == 1, "First charge should be ready after a sustained turn")
	Input.action_release("steer_right")
	Input.action_release("nitro")
	await _ticks(3)
	_check(cart.boost_time > 0.75, "Clean drift release failed to boost")
	await _ticks(92)
	var heading := cart.global_basis.z
	Input.action_press("nitro")
	Input.action_press("steer_left")
	await _ticks(87)
	var bend := rad_to_deg(heading.signed_angle_to(cart.global_basis.z, Vector3.UP))
	_check(bend >= 72.0 and bend <= 108.0 and cart.drift_tier() == 2, "Held keyboard drift turned %.1f degrees" % bend)
	Input.action_press("brake")
	await _ticks(3)
	_check(not cart.drifting and cart.boost_time == 0.0, "Braking should cancel a drift")
	Input.action_release("brake")
	Input.action_release("steer_left")
	Input.action_release("nitro")
	# Nitro tank: faster than flat out, burns down, then refills.
	await _ticks(120)
	var cruise := cart.speed_kmh()
	var full := cart.nitro
	Input.action_press("boost")
	await _ticks(45)
	_check(cart.nitro_active and cart.speed_kmh() > cruise * 1.2, "Nitro button didn't speed the cart up")
	_check(cart.nitro < full - 15.0, "Nitro didn't burn any fuel")
	for i in 400:
		await _ticks(1)
		if not cart.nitro_active:
			break
	_check(not cart.nitro_active and cart.nitro < 1.0, "Nitro never ran dry")
	await _ticks(60)
	_check(not cart.nitro_active and cart.nitro > 2.0, "Holding the button on an empty tank should let it refill")
	Input.action_release("boost")
	Input.action_release("accelerate")
	print("Handling | reverse %.1f km/h | keyboard drift %.1f degrees" % [reverse, bend])
	# A landing where the camera can see the look-ahead point over the
	# crest but would lose sight of the bottom of the cart.
	cart.respawn_at(Transform3D(Basis.IDENTITY, Vector3.UP * 0.2))
	cart.locked = true
	var cam := ChaseCamera.new()
	cam.vehicle = cart
	track.add_child(cam)
	var crest := CollisionShape3D.new()
	var step := BoxShape3D.new()
	step.size = Vector3(4.0, 1.45, 0.2)
	crest.shape = step
	crest.position = Vector3(0.0, 0.725, -2.0)
	ground.add_child(crest)
	await _ticks(36)
	var ray := PhysicsRayQueryParameters3D.create(cart.global_position + Vector3.UP * 0.45, cam.global_position, GameManager.LAYER_WORLD)
	_check(cam._lift > 0.1 and track.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(), "Crest blocked the chase view")
	crest.queue_free()
	await _ticks(48)
	_check(cam._lift < 0.01, "Chase camera stayed elevated after landing")
	await _dispose(track)


func _camera_event(cam: ChaseCamera) -> void:
	var e := InputEventAction.new()
	e.action = "camera_toggle"
	e.pressed = true
	cam._unhandled_input(e)


func _race() -> void:
	GameManager.selected_character = "stan"
	var scene: Node3D = load(GameManager.SLOW_RACE_SCENE).instantiate()
	var race := scene.get_node("RaceManager") as RaceManager
	race.countdown_seconds = 1
	_mount(scene)
	var cam := scene.get_node("ChaseCamera") as ChaseCamera
	var room := scene.get_node("Track/Decor") as Node3D
	var volume: AABB = room.camera_volume()
	var player := race.player
	var d := player.rider as FredDriver
	_check(d.model.scene_file_path.ends_with("stan.glb"), "Stan isn't using the custom mesh")
	_check(d.skeleton.get_bone_count() == 28, "Stan rig joint count changed")
	_check(player.get_node_or_null("RollingAudio") != null, "Missing scooter motor")
	_check(race.racers.size() == 8, "Race grid should be 8 racers")
	_check(not player.nitro_tank_enabled, "Slow Race should have no nitro tank")
	var traffic := preload("res://scripts/camera/racer_visibility.gd").new()
	var other: DerbyVehicle = race.racers[0].vehicle if race.racers[0].vehicle != player else race.racers[1].vehicle
	var mesh: MeshInstance3D = other.find_children("*", "MeshInstance3D", true, false)[0]
	var opacity := mesh.transparency
	var eye := other.global_position + Vector3(0.0, 0.56, -2.0)
	traffic.update([other], player, eye, eye + Vector3.BACK * 4.0, 0.2)
	_check(mesh.transparency > opacity, "Blocking racer hid the player")
	traffic.update([other], player, eye, eye + Vector3.RIGHT * 4.0, 0.2)
	_check(is_equal_approx(mesh.transparency, opacity), "Racer stayed transparent outside the sightline")
	_check(not race._music.playing and race._music.bus == Sfx.MUSIC, "Music played before GO or uses wrong bus")
	var outside := 0
	for i in 62:
		if race.launch_window and not Input.is_action_pressed("accelerate"):
			Input.action_press("accelerate")
		outside += _outside(cam, room, volume)
		await _ticks(1)
	_check(race.started and player.boost_time > 0.0, "Late launch didn't award a boost")
	_check(race._music.playing and race._music.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD, "Race music isn't looping")
	Input.action_release("accelerate")
	var ui_bus := AudioServer.get_bus_index(Sfx.CUES)
	var music_bus := AudioServer.get_bus_index(Sfx.MUSIC)
	GameManager.settings["music_volume"] = 0.0
	GameManager.settings_changed.emit()
	_check(AudioServer.is_bus_mute(music_bus) and not AudioServer.is_bus_mute(ui_bus), "Music slider affected other sounds")
	GameManager.settings.merge({"music_volume": 0.55, "cam_height": 2.0, "cam_distance": 1.8, "cam_shake": 2.0, "killcam": 3}, true)
	GameManager.settings_changed.emit()
	_check(not AudioServer.is_bus_mute(music_bus), "Music stayed muted")
	for view in 3:
		_camera_event(cam)
		cam.add_trauma(1.0)
		for i in 14:
			await _ticks(1)
			outside += _outside(cam, room, volume)
	# Use the actual rider and limb signal. Check that overlapping slow motion
	# doesn't keep running in the pause screen or survive a camera skip.
	player.immune_time = 0.0
	var arm := d.get_limb_node("LeftForeArm")
	var x_start := player.to_local(arm.global_position).x
	d.sever("LeftForeArm")
	_check(cam.in_action_shot() and cam._action_node == arm, "Camera missed Stan's forearm")
	race._slowmo(race.wipeout_slowmo, race.wipeout_slowmo_seconds)
	_check(is_equal_approx(Engine.time_scale, race.limb_slowmo), "Wipeout overrode the limb camera")
	await _ticks(26)
	_check(player.to_local(arm.global_position).x > x_start + 0.23, "Forearm stayed inside the rider")
	_check(player.to_local(cam.global_position).x > 0.0 and not cam.is_position_behind(arm.global_position), "Limb shot framed the wrong side")
	GameManager.set_paused(true)
	var remain := race._slowmo_left
	await _ticks(12)
	_check(is_equal_approx(remain, race._slowmo_left), "Pause consumed slow-motion time")
	GameManager.set_paused(false)
	_camera_event(cam)
	_check(not cam.in_action_shot() and Engine.time_scale == 1.0, "Camera skip didn't return to normal speed")
	GameManager.settings["killcam"] = 0
	d.sever("RightForeArm")
	_check(not cam.in_action_shot(), "Disabled limb shots still fired")
	var marker := Node3D.new()
	scene.add_child(marker)
	for pos in [Vector3(5.35, 0.40, 30), Vector3(-5.35, 0.40, 91), Vector3(0, 0.40, 251)]:
		var yaw := -signf(pos.x) * PI * 0.5 if pos.x else PI
		player.respawn_at(Transform3D(Basis(Vector3.UP, yaw), pos))
		player.immune_time = 2.0
		var clearance := (cam.global_position - player.global_position).slide(Vector3.UP).length()
		_check(clearance > 2.5 and not _outside(cam, room, volume), "Wall pinned the camera to the rider")
		_check(d._loose.is_empty(), "Respawn didn't repair Stan's rig")
		marker.global_position = pos + Vector3.UP * 1.6
		cam.action_shot(marker, 0.55)
		cam.add_trauma(1.0)
		for i in 36:
			marker.position.y += 0.085
			await _ticks(1)
			outside += _outside(cam, room, volume)
		_check(not cam.in_action_shot(), "Camera failed to ease back to chase")
	_check(outside == 0, "Camera left the hall on %d frames" % outside)
	GameManager.settings.merge({"cam_height": 0.5, "cam_distance": 0.6}, true)
	GameManager.settings_changed.emit()
	cam._view = 2
	player.respawn_at(Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(5.02, 0.1, 101)))
	await _ticks(20)
	var tight := (cam.global_position - player.global_position).slide(Vector3.UP).length()
	_check(tight >= 1.8 and not _outside(cam, room, volume), "Close view clipped into Stan's seat")
	print("Hall | out-of-bounds frames %d | track %.1f s" % [outside, race._music.stream.get_length()])
	race._finish(race._state(player))
	var player_time := race._state(player).finish_time
	await _ticks(58)
	_check(not race._music.playing, "Music continued after results")
	_check(is_equal_approx(race.progress_of(player), 1.0), "Completed sprint reported the wrong distance")
	race._finish(race._state(other))
	await _ticks(15)
	var other_time := race._state(other).finish_time
	_check(other_time > player_time and race._state(player).finish_time == player_time, "Finishing froze another racer's clock")
	_check(scene.get_node("HUD")._results._times[1].text == RaceManager.format_time(other_time), "Results missed a late finisher")
	await _dispose(scene)
	_check(Engine.time_scale == 1.0, "Time scale leaked on exit")


## Superspeed doubles the dog park's speed, and the course map follows everyone.
func _superspeed() -> void:
	var top := {}
	for path in [GameManager.RACE_SCENE, GameManager.SUPER_RACE_SCENE]:
		GameManager.selected_character = "cyril"
		var scene: Node3D = load(path).instantiate()
		var race := scene.get_node("RaceManager") as RaceManager
		race.countdown_seconds = 1
		_mount(scene)
		await _ticks(30)
		# Still counting down: after GO a bot may fire its nitro right away.
		for s in race.racers:
			_check(s.vehicle.nitro_tank_enabled and is_equal_approx(s.vehicle.nitro, s.vehicle.nitro_capacity), "Racer started without a full nitro tank")
		await _ticks(34)
		var map: CourseMap = scene.get_node("HUD").course_map
		_check(map != null and map._faces.size() == 8, "Course map is missing racers")
		var player := race.player
		_check(map.map_point(player.global_position).distance_to(map._course[0]) < 25.0, "Player isn't at the start of the map")
		var before := map.map_point(player.global_position)
		Input.action_press("accelerate")
		await _ticks(270)
		Input.action_release("accelerate")
		_check(map.map_point(player.global_position).distance_to(before) > 20.0, "Player didn't move on the map")
		for s in race.racers:
			_check(Rect2(Vector2.ZERO, map.size).has_point(map.map_point(s.vehicle.global_position)), "Racer drawn off the map")
		await _dispose(scene)
		# Time the speed alone on the track: traffic makes it a lottery.
		var solo: Node3D = load(path).instantiate()
		solo.racer_count = 1
		solo.get_node("RaceManager").countdown_seconds = 1
		_mount(solo)
		player = solo.get_node("RaceManager").player
		await _ticks(64)
		Input.action_press("accelerate")
		await _ticks(200)
		top[path] = player.speed_kmh()
		Input.action_release("accelerate")
		await _dispose(solo)
	var ratio: float = top[GameManager.SUPER_RACE_SCENE] / top[GameManager.RACE_SCENE]
	print("Superspeed | %.1f km/h against %.1f in the dog park (x%.2f)" % [top[GameManager.SUPER_RACE_SCENE], top[GameManager.RACE_SCENE], ratio])
	_check(ratio > 1.8 and ratio < 2.2, "Superspeed isn't double the dog park's speed")


func _outside(cam: Camera3D, room: Node3D, volume: AABB) -> int:
	var p := room.to_local(cam.global_position)
	return int(not p.is_finite() or p.distance_to(p.clamp(volume.position, volume.end)) > 0.001)


func _menu() -> void:
	var title: Node = load(GameManager.TITLE_SCENE).instantiate()
	_mount(title)
	await _ticks(4)
	var race := get_tree().get_first_node_in_group("race_manager") as RaceManager
	_check(race.demo and race._music == null, "Title demo should have no music")
	for c in GameManager.ROSTER:
		_check(GameManager.portrait_for(c.id) != null, "Missing portrait for " + c.id)
	await _pad(JOY_BUTTON_A)
	_check(title._menu_open, "Controller failed to open the mode menu")
	await _pad(JOY_BUTTON_B)
	_check(not title._menu_open, "Controller failed to back out of the menu")
	await _pad(JOY_BUTTON_A)
	await _pad(JOY_BUTTON_DPAD_DOWN)
	await _pad(JOY_BUTTON_A)
	_check(title._leaving and GameManager.mode == "super", "D-pad and A failed to start Superspeed")
	_check(GameManager.race_scene() == GameManager.SUPER_RACE_SCENE, "Superspeed leads to the wrong race")
	await _dispose(title)


func _pad(index: JoyButton) -> void:
	for down in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = index
		event.pressed = down
		Input.parse_input_event(event)
		await _ticks(3)


func _field_test(mode: String, test_seed: int, seconds: int) -> void:
	seed(test_seed)
	var scene: Node3D = load({"hall": GameManager.SLOW_RACE_SCENE, "super": GameManager.SUPER_RACE_SCENE}.get(mode, GameManager.RACE_SCENE)).instantiate()
	scene.demo = true
	_mount(scene)
	var race := scene.get_node("RaceManager") as RaceManager
	var pace := {} # total distance over time without a boost
	var counts := {"ko": 0, "limbs": 0, "drifts": 0, "boosts": 0}
	var previous := {}
	for s in race.racers:
		var v := s.vehicle
		previous[v] = Vector2i.ZERO
		pace[v] = Vector2.ZERO
		v.rider_ejected.connect(func(reason):
			counts.ko += 1
			counts[reason] = counts.get(reason, 0) + 1)
		v.limb_lost.connect(func(_part): counts.limbs += 1)
	for i in seconds * Engine.physics_ticks_per_second:
		await _ticks(1)
		for s in race.racers:
			var v := s.vehicle
			if v.drifting and not previous[v].x:
				counts.drifts += 1
			if v.nitro_active and not previous[v].y:
				counts.boosts += 1
			previous[v] = Vector2i(int(v.drifting), int(v.nitro_active))
			if v.has_rider() and not v.on_lift and not v.nitro_active:
				pace[v] += Vector2(v.speed_kmh(), 1.0)
	var mean := 0.0
	var speed := 0.0
	for s in race.get_standings():
		var progress := race.progress_of(s.vehicle)
		var kmh: float = pace[s.vehicle].x / maxf(pace[s.vehicle].y, 1.0)
		speed += kmh / race.racers.size()
		print("RACER %s %.3f laps, %.1f km/h unboosted" % [s.vehicle.racer_name, progress, kmh])
		mean += progress
		_check(s.vehicle.global_position.is_finite(), "Invalid position")
	mean /= race.racers.size()
	print("FIELD %s %d %ds mean %.3f laps, %.1f km/h %s" % [mode, test_seed, seconds, mean, speed, counts])
	_check(mean > 0.0 and race.racers.size() == scene.racer_count, "Grid failed to advance")
	await _dispose(scene)
