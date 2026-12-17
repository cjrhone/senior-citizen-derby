class_name FredDriver
extends DerbyDriver
## Fred as an ACTIVE RAGDOLL: his body is always physics. A hidden "ghost"
## copy of Fred plays the animations, and every physics tick each body part
## is pushed toward the ghost's pose ("muscles"). Weak muscles = floppy,
## wobbly Fred; zero muscles = full ragdoll. His hips and hands are also
## pulled toward the cart's handle, so he physically runs after it, and can
## lose his grip if he gets snagged.
##
## Root of this node = Fred's feet, facing +Z. The cart's DriverAnchor marker
## is placed so Fred's hands land on the handle.

@export_group("Look")
## Fred's tinfoil hat. Parented to the head bone.
@export var hat_scene: PackedScene
@export var hat_offset := Vector3(0, 0.3, -0.02)
@export var hat_scale := 1.1
## Tint drawn over Fred. Leave alpha at 0 for normal Fred.
@export var tint := Color(0, 0, 0, 0)
@export var nametag := ""
## Solid colour for the whole body (alpha 0 = keep the model's texture).
## Used to make quick stand-in racers out of Fred's mesh.
@export var body_color := Color(0, 0, 0, 0)
## Procedural extra on the head: "", "cap", "bandage" or "bun".
@export var accessory := ""
@export var accessory_color := Color(0.85, 0.1, 0.1)
## Wrap the arms, legs, torso and neck in plaster (Gurney Gary).
@export var body_cast := false

@export_group("Seat")
## "push" = runs behind the cart (Fred). "sit" = sits upright (wheelchair).
## "recline" = lies on his back, propped up on his elbows (stretcher).
## "stand" = stands on a platform holding a handlebar, leaning into turns (Segway).
@export_enum("push", "sit", "recline", "stand") var pose_mode := "push"
## "stand": how far the whole body leans into a full turn (radians).
@export var stand_lean := 0.3
## "stand": what they're standing on. "segway" = hands on the bar,
## "crutches" = a crutch under each arm and the bad leg held up,
## "elliptical" = striding on the pedals, arms pumping the handles.
@export_enum("segway", "crutches", "elliptical") var stand_style := "segway"
## "sit": forward lean of the upper body (radians).
@export var seat_lean := 0.12
## "sit": lean into turns (radians at full steer), e.g. on a bicycle.
@export var seat_roll := 0.0
## "sit": legs go round with pose_phase (bicycle pedals).
@export var pedal_legs := false
## How far back the upper body lies when reclining (radians from upright).
@export var recline_angle := 1.05
## Thigh and knee bend when sitting (radians).
@export var seat_thigh := 1.45
@export var seat_knee := 1.5
## How firmly the seated body is held in its pose (0..1).
@export_range(0.0, 1.0) var seat_hold := 0.35
@export var can_punch := true
@export var can_kick := true
## Where a sitting racer's hands go: on the armrests or up on handlebars.
@export_enum("armrests", "handlebars") var sit_hands := "armrests"

@export_group("Muscles")
## Overall muscle strength, 0..1. Lower = floppier Fred.
@export_range(0.0, 1.0) var muscle := 0.55
## How hard the hips are hauled toward the cart (0..1).
@export_range(0.0, 1.0) var hip_pull := 0.6
## How hard the hands grip the handle (0..1).
@export_range(0.0, 1.0) var grip := 0.35
## If Fred's hips end up this far (m) from where they should be, he lets go.
@export var snag_distance := 1.2
## Seconds of stagger recovery per full stagger.
@export var stagger_recovery := 1.2

@export_group("Legs")
## Procedural legs: walk when slow, flailing run when fast. Off = use the
## push animation's legs.
@export var goofy_legs := true
## Speed (m/s) where the shuffle-walk has fully turned into a run.
@export var run_speed := 2.5
## Thigh swing at full run (radians). Over ~1.2 gets very silly.
@export var run_stride := 1.0
@export var walk_stride := 0.35
## Strides per second per m/s of speed.
@export var cadence := 0.38
## How random each stride is (0 = metronome, 1 = drunk).
@export_range(0.0, 1.0) var dumbness := 0.6
## Extra stride/cadence/lean while speeding up (0 = none).
@export_range(0.0, 1.0) var accel_effort := 0.8
## How much the hips bounce while running (m).
@export var hip_bounce := 0.07
## Extra hip height at full run, so his feet skim instead of drag (m).
@export var run_hip_lift := 0.04
## Forward lean of the body at full run (radians).
@export var run_lean := 0.25
## Foot friction. Low = feet skate over the road instead of snagging.
@export var foot_friction := 0.15

@export_group("Floating")
## Speed (m/s) where Fred starts to float off the ground behind the cart.
@export var float_speed := 7.0
## Speed (m/s) where he's fully airborne. Nitro always floats him.
@export var float_full_speed := 10.0
## How far his body swings up behind the handle when floating (radians).
@export var float_angle := 1.1
## How much gravity is cancelled for his body while floating (0..1).
@export_range(0.0, 1.0) var float_lift := 0.9

@export_group("Limbs")
## Arms and legs come off after enough damage.
@export var limbs_fall_off := true
## Damage an arm or leg can take before it comes off.
@export var limb_health := 100.0
## Impact speed (m/s) into a limb before it starts to hurt.
@export var limb_hit_speed := 3.5
## Limb damage per m/s of impact speed above limb_hit_speed.
@export var limb_hit_damage := 15.0
## Limb health regained per second, after 2 s without a hit.
@export var limb_regen := 6.0
## Share of the cart's crash damage passed on to a random arm or leg.
@export var crash_limb_share := 0.9

@export_group("Brawling")
## Punch or kick any racer who gets right next to Fred.
@export var auto_attack := true
## How close (m, hips to hips) another racer has to be.
@export var attack_range := 1.8
## Seconds between swings (randomised a bit).
@export var attack_cooldown := 1.3
@export var punch_damage := 17.0
@export var kick_damage := 22.0
## Damage to the arm or leg that gets hit.
@export var strike_limb_damage := 35.0
## How fast the fist or foot flies out (m/s).
@export var strike_speed := 15.0
## Fred turns his head toward racers within this distance (m), and always
## toward whoever he's hitting, even behind him.
@export var glare_range := 3.0
## Furthest the head (plus a bit of the chest) will twist round (degrees).
@export var max_look_angle := 110.0
## Seconds to keep looking after the other racer has gone, before the head
## snaps back to the front.
@export var look_linger := 0.3
## A quick look at a racer nearby lasts this long (s), then eyes go back on
## the road for glance_cooldown seconds. Whoever is being hit is always
## watched.
@export var glance_time := 1.2
@export var glance_cooldown := 2.5
## How long (s) a strike takes, wind-up included. Lower = snappier.
@export var strike_time := 0.3
## Sideways shove (m/s) the whole vehicle gets toward whoever is being hit.
@export var strike_lunge := 1.6
## How far past the fist or foot a punch or kick still connects (m).
@export var strike_reach := 0.15
## When both a punch and a kick are possible, the odds of kicking.
@export_range(0.0, 1.0) var kick_chance := 0.5
## Multiplies how hard a kick shoves the victim's ride (Elliptical Elaine).
@export var kick_shove := 1.0
## Grab: both arms clamp onto the nearest racer's limb and try to rip it off.
@export var can_grab := false
## "Left" or "Right": only swing at racers on that side ("" = either).
## Mavis sits on the right of the golf cart with the club in her right hand.
@export var strike_side_only := ""
## Odds of grabbing instead of punching or kicking when a grab is possible.
@export_range(0.0, 1.0) var grab_chance := 0.4
## How long a grab lasts (s), and limb damage per second while hanging on.
@export var grab_time := 1.8
@export var grab_damage := 70.0
## Joust with an IV pole held in the right hand (Gurney Gary): much longer
## reach and a harder shove than a fist.
@export var iv_lance := false
@export var lance_reach := 2.0
@export var lance_range := 3.2
## Lob things (Gail's soup cans) at racers who are near but out of reach.
@export var can_throw := false
@export var throw_scene: PackedScene
## Racers between these distances (m) get something thrown at them.
@export var throw_range := Vector2(2.2, 12.0)
@export var throw_cooldown := 2.2
@export var throw_damage := 12.0
## Seconds for the whole throwing motion.
@export var throw_time := 0.55

@export_group("Gore")
## Chainsaw cane: chance a head hit takes the head, and a body hit cuts the
## victim in half at the waist (otherwise a random limb comes off).
@export var saw_head_chance := 0.5
@export var saw_waist_chance := 0.35
## Seconds that lost limbs and stumps keep dripping.
@export var drip_seconds := 10.0

@export_group("Riding")
## How Fred's pose shifts when he hops onto the back of the cart.
@export var ride_offset := Vector3(0, -0.3, 0.2)
## Pushing speed (m/s) at which the push-run animation plays at normal speed.
@export var run_anim_speed := 5.0

@export_group("Ragdoll")
@export var total_mass := 60.0
@export var vehicle_collision_delay := 0.35

const BONE_PREFIX := "mixamorig_"
# bone: [child bone that sets length/direction, radius, joint, mass share, limit a, limit b]
# cone limits = swing, twist (deg). hinge limits = lower, upper (deg).
const RAGDOLL := {
	"Hips": ["Spine1", 0.13, "none", 0.20, 0, 0],
	"Spine1": ["Neck", 0.14, "cone", 0.22, 25, 45],
	"Head": ["HeadTop_End", 0.11, "cone", 0.08, 40, 110],
	"LeftArm": ["LeftForeArm", 0.05, "cone", 0.03, 80, 40],
	"LeftForeArm": ["LeftHand", 0.045, "hinge", 0.02, -120, 120],
	"RightArm": ["RightForeArm", 0.05, "cone", 0.03, 80, 40],
	"RightForeArm": ["RightHand", 0.045, "hinge", 0.02, -120, 120],
	"LeftUpLeg": ["LeftLeg", 0.075, "cone", 0.10, 70, 20],
	"LeftLeg": ["LeftFoot", 0.055, "hinge", 0.06, -130, 130],
	"LeftFoot": ["LeftToe_End", 0.045, "hinge", 0.02, -40, 40],
	"RightUpLeg": ["RightLeg", 0.075, "cone", 0.10, 70, 20],
	"RightLeg": ["RightFoot", 0.055, "hinge", 0.06, -130, 130],
	"RightFoot": ["RightToe_End", 0.045, "hinge", 0.02, -40, 40],
}
# Per-bone muscle: [rotation strength, position strength]. Position drive is
# what physically drags Fred along (hips) and holds the handle (forearms).
const MUSCLES := {
	"Hips": [1.0, 1.0],
	"Spine1": [0.8, 0.0],
	"Head": [0.45, 0.0],
	"LeftArm": [0.5, 0.0],
	"LeftForeArm": [0.5, 1.0],
	"RightArm": [0.5, 0.0],
	"RightForeArm": [0.5, 1.0],
	"LeftUpLeg": [0.7, 0.0],
	"LeftLeg": [0.6, 0.0],
	"LeftFoot": [0.4, 0.0],
	"RightUpLeg": [0.7, 0.0],
	"RightLeg": [0.6, 0.0],
	"RightFoot": [0.4, 0.0],
}
const LIMB_BONES := ["LeftArm", "LeftForeArm", "RightArm", "RightForeArm", "LeftUpLeg", "LeftLeg", "LeftFoot", "RightUpLeg", "RightLeg", "RightFoot"]
# Which limb bones come off with each one.
const LIMB_CHILDREN := {
	"LeftArm": ["LeftForeArm"], "RightArm": ["RightForeArm"],
	"LeftUpLeg": ["LeftLeg", "LeftFoot"], "RightUpLeg": ["RightLeg", "RightFoot"],
	"LeftLeg": ["LeftFoot"], "RightLeg": ["RightFoot"],
	# Cut in half at the waist: everything from the belly button up.
	"Spine1": ["Head", "LeftArm", "LeftForeArm", "RightArm", "RightForeArm"],
	"Head": [],
}
# Chance weights for which limb a crash hurts.
const LIMB_WEIGHTS := {
	"LeftArm": 1.0, "LeftForeArm": 1.5, "RightArm": 1.0, "RightForeArm": 1.5,
	"LeftUpLeg": 0.8, "LeftLeg": 1.2, "LeftFoot": 0.6, "RightUpLeg": 0.8, "RightLeg": 1.2, "RightFoot": 0.6,
}
# Where a cut limb leaves a stump on the body.
const STUMP_PARENT := {
	"LeftArm": "Spine1", "RightArm": "Spine1", "LeftForeArm": "LeftArm", "RightForeArm": "RightArm",
	"LeftUpLeg": "Hips", "RightUpLeg": "Hips", "LeftLeg": "LeftUpLeg", "RightLeg": "RightUpLeg",
	"LeftFoot": "LeftLeg", "RightFoot": "RightLeg",
	"Spine1": "Hips", "Head": "Spine1",
}
## Cuts that finish a racer off (head, waist). Split down the middle is
## slice_vertical().
const FATAL_CUTS := ["Head", "Spine1"]
const BODY_SLAB := preload("res://scripts/characters/body_slab.gd")
const LANCE_BUTT := 0.5 # how far the IV pole sticks out behind Gary's fist
const STRIKE_WINDUP := 0.35 # share of the strike spent winding up
const MAX_DRIVE_SPIN := 25.0
const MAX_DRIVE_SPEED := 9.0

@onready var model: Node3D = $Model

var ghost: Node3D
var ghost_skeleton: Skeleton3D
var skeleton: Skeleton3D
var anim_player: AnimationPlayer
var anim_tree: AnimationTree
var playback: AnimationNodeStateMachinePlayback
var simulator: PhysicalBoneSimulator3D
var bones := {} # short name -> PhysicalBone3D
var bone_ids := {} # short name -> bone index

var _vehicle: PhysicsBody3D
var _anchor: Node3D
var _seated := false
var _active := false # muscles on
var _riding := false
var _ride_blend := 0.0
var _stagger := 0.0
var _snag_time := 0.0
var _prev_cart_vel := Vector3.ZERO # for the push-back on the ride
var _nitro := false
var _speed := 0.0
var _steer := 0.0 # -1 (right) .. 1 (left), for the standing lean
## Radians, driven by the ride's script: pedal crank (bicycle, elliptical)
## or crutch vault (one step per TAU).
var pose_phase := 0.0
var _gait_phase := 0.0
var _stride_mult := [1.0, 1.0]
var _leg_sign := {}
var _leg_ids := {}
var _fly := 0.0
var _accel := 0.0
var _hand_ids: Array[int] = []
var _limb_hp := {}
var _limb_hit_age := 0.0
var _loose := {} # short name -> true for every bone that has come off
var _severed: Array[String] = [] # the bones where the cuts happened
var _severed_limbs: Array[Node3D] = []
var _hider: LimbHider
var _drips: Array[Node] = []
var _slabs: Array[Node3D] = [] # the two halves after slice_vertical()
var _bone_layers := {} # saved while the body is hidden after a split
## True once the racer's been cut in half (or lost their head) until respawn.
var sliced := false
var _strike := "" # "", "punch", "kick", "throw" or "grab"
var _grab_limb := ""
var _grab_latched := false
var _strike_t := 0.0
var _strike_side := "Left"
var _strike_target: FredDriver
var _strike_hit := false
var _strike_dir := Vector3.FORWARD
var _attack_cd := 1.0
var _throw_cd := 2.0
# Power-ups (see ItemEffects).
## Painkillers: the next hit is soaked up.
var shielded := false
## Prune Juice: the next punch or kick sends the victim flying.
## Prune Juice: seconds of double attack speed left.
var prune_time := 0.0
## Chainsaw Cane: seconds left.
var chainsaw_time := 0.0
var _shield_fx: Node3D
var _power_fx: Node3D
var _saw_fx: Node3D
var _lance_fx: Node3D
var _lance_hand := -1
var _lance_dir := Vector3.ZERO
var _saw_snd: AudioStreamPlayer3D
var _prosthetic_fx: Array[Node] = []
## Who last hit us, and when (for blaming limb losses on someone).
var _last_hit_by: FredDriver
var _last_hit_time := -100.0
var _look_yaw := 0.0 # how far Fred's head is turned to glare at someone
var _look_linger := 0.0
var _glance := 0.0 # > 0: time spent glancing; < 0: cooldown left
var _snap_back := 0.0 # > 0 while the neck is being yanked back to the front
var _body_mat: StandardMaterial3D


## Collapses the cut-off bones on the body mesh, after the ragdoll runs.
class LimbHider extends SkeletonModifier3D:
	var ids: Array[int] = []
	func _process_modification() -> void:
		var sk := get_skeleton()
		for id in ids:
			# Pull the cut bone back to its socket and shrink it to nothing.
			sk.set_bone_pose_position(id, sk.get_bone_rest(id).origin)
			sk.set_bone_pose_scale(id, Vector3.ONE * 0.0001)


## Re-poses the visible body from the physics bones' INTERPOLATED transforms.
## PhysicalBoneSimulator3D poses the skin from the raw physics state, which
## only changes once per physics tick (60 Hz), while the cart, the camera and
## Fred's own node are drawn interpolated every frame. On a 120 Hz screen the
## body (and the busy jacket pattern most of all) stepped every other frame
## and slid against the cart, which reads as a smear. Runs right after the
## simulator, before LimbHider.
class PoseSmoother extends SkeletonModifier3D:
	var chain: Array = [] # [bone id, PhysicalBone3D], parents first
	func _process_modification() -> void:
		var sk := get_skeleton()
		var inv := sk.get_global_transform_interpolated().affine_inverse()
		for entry in chain:
			var pb: PhysicalBone3D = entry[1]
			if is_instance_valid(pb):
				sk.set_bone_global_pose(entry[0], inv * pb.get_global_transform_interpolated() * pb.body_offset.affine_inverse())


## A cut-off arm or leg: a second copy of Fred's mesh where only that limb
## is visible, posed every frame from the loose physics bones.
class SeveredLimb extends Node3D:
	var skel: Skeleton3D
	var chain: Array = [] # [bone id, PhysicalBone3D]
	var hidden_roots: Array[int] = [] # rest of the body, shrunk to a point
	func _process(_delta: float) -> void:
		var inv := skel.global_transform.affine_inverse()
		for i in chain.size():
			var pb: PhysicalBone3D = chain[i][1]
			if not is_instance_valid(pb):
				return
			var g: Transform3D = inv * pb.get_global_transform_interpolated() * pb.body_offset.affine_inverse()
			if i == 0:
				skel.set_bone_pose(chain[i][0], g)
				# Shrink the rest of the body into the stump so nothing
				# stretches across the track.
				for r in hidden_roots:
					skel.set_bone_pose(r, Transform3D(Basis().scaled(Vector3.ONE * 0.0001), g.origin))
			else:
				# Global pose: also works through bones that have no physics
				# body of their own (neck, shoulders on a top half).
				skel.set_bone_global_pose(chain[i][0], g)


func _ready() -> void:
	add_to_group("derby_drivers")
	top_level = true
	skeleton = model.find_children("*", "Skeleton3D", true, false)[0]
	# The ghost is an invisible second Fred that plays the animations.
	ghost = load(model.scene_file_path).instantiate()
	ghost.name = "Ghost"
	add_child(ghost)
	ghost.visible = false
	ghost_skeleton = ghost.find_children("*", "Skeleton3D", true, false)[0]
	anim_player = ghost.find_children("*", "AnimationPlayer", true, false)[0]
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mesh.extra_cull_margin = 4.0
	_setup_animations()
	_build_ragdoll()
	_calibrate_legs()
	for h in ["LeftHand", "RightHand"]:
		_hand_ids.append(ghost_skeleton.find_bone(BONE_PREFIX + h))
	var smoother := PoseSmoother.new()
	smoother.name = "PoseSmoother"
	for short_name in bones:
		smoother.chain.append([bone_ids[short_name], bones[short_name]])
	skeleton.add_child(smoother) # after the simulator, before LimbHider
	_hider = LimbHider.new()
	_hider.name = "LimbHider"
	skeleton.add_child(_hider) # after the ragdoll simulator, so it runs last
	for short_name in bones:
		PhysicsServer3D.body_set_max_contacts_reported(bones[short_name].get_rid(), 4)
	_reset_limbs()
	_apply_look()


func is_seated() -> bool:
	return _seated


func get_focus_body() -> Node3D:
	return bones.get("Hips", self)


## Knock the wind out of Fred: muscles go weak for a moment.
func stagger(amount: float) -> void:
	_stagger = clampf(_stagger + amount, 0.0, 0.9)


func set_nitro(on: bool) -> void:
	_nitro = on


func seat_on(vehicle: PhysicsBody3D, anchor: Node3D) -> void:
	_vehicle = vehicle
	_anchor = anchor
	_seated = true
	_active = true
	_riding = false
	_ride_blend = 0.0
	_fly = 0.0
	_strike = ""
	_attack_cd = 1.0
	_throw_cd = 2.0
	_stagger = 0.0
	_snag_time = 0.0
	_prev_cart_vel = (vehicle as RigidBody3D).linear_velocity if vehicle is RigidBody3D else Vector3.ZERO
	ghost.position = Vector3.ZERO
	anim_tree.active = true
	playback.start("push", true)
	global_transform = _anchor_transform(0.0)
	reset_physics_interpolation()
	# Teleport the body: copy the ghost's pose, then restart the simulation.
	anim_tree.advance(0.0)
	if simulator.is_simulating_physics():
		simulator.physical_bones_stop_simulation()
	for i in skeleton.get_bone_count():
		skeleton.set_bone_pose(i, ghost_skeleton.get_bone_pose(i))
	# Move every body home first: joints are built from where the bodies
	# are, so a limb left lying down the track must be back before they are.
	var sxf := skeleton.global_transform
	for n in bones:
		var b: PhysicalBone3D = bones[n]
		b.global_transform = sxf * skeleton.get_bone_global_pose(bone_ids[n]) * b.body_offset
	_reattach_limbs()
	for fx in _prosthetic_fx:
		if is_instance_valid(fx):
			fx.queue_free()
	_prosthetic_fx.clear()
	for b: PhysicalBone3D in bones.values():
		b.add_collision_exception_with(vehicle)
	simulator.physical_bones_start_simulation()
	for b: PhysicalBone3D in bones.values():
		b.linear_velocity = Vector3.ZERO
		b.angular_velocity = Vector3.ZERO
		b.reset_physics_interpolation()
	seated.emit()


## Go limp. The body already carries its own momentum; extra is added on top.
func eject(inherited_velocity: Vector3, _inherited_angular: Vector3, _pivot: Vector3) -> void:
	if not _seated:
		return
	_seated = false
	_active = false
	var extra := Vector3.ZERO
	if _vehicle is RigidBody3D:
		extra = inherited_velocity - (_vehicle as RigidBody3D).linear_velocity
	for b: PhysicalBone3D in bones.values():
		b.linear_velocity += extra
	var vehicle := _vehicle
	get_tree().create_timer(vehicle_collision_delay).timeout.connect(func():
		if is_instance_valid(vehicle) and not _seated:
			for b in bones.values():
				b.remove_collision_exception_with(vehicle)
	)
	ejected.emit()


func update_drive_state(speed: float, steer: float, riding: bool) -> void:
	if not _seated:
		return
	var dt := get_physics_process_delta_time()
	_accel = lerpf(_accel, (speed - _speed) / dt, 0.15)
	_speed = speed
	_steer = steer
	if riding != _riding:
		_riding = riding
		playback.travel("ride" if riding else "push")
	var run := clampf(absf(speed) / run_anim_speed, 0.0, 1.0)
	anim_tree.set("parameters/push/blend/blend_position", Vector2(steer, run))
	var anim_scale := clampf(absf(speed) / run_anim_speed, 0.6, 1.6)
	if _nitro:
		anim_scale *= 1.6 # legs going like the clappers
	anim_tree.set("parameters/push/scale/scale", anim_scale)
	anim_tree.set("parameters/ride/blend_position", steer)


func celebrate() -> void:
	if _seated:
		playback.travel("victory")


func _anchor_transform(delta: float) -> Transform3D:
	# Predict where the anchor will be after this physics step.
	var xform := _anchor.global_transform
	if _vehicle is RigidBody3D:
		var rb := _vehicle as RigidBody3D
		var w := rb.angular_velocity
		var rot := Basis.IDENTITY
		if w.length() > 0.0001:
			rot = Basis(w.normalized(), w.length() * delta)
		var center := rb.global_position
		xform.origin = center + rb.linear_velocity * delta + rot * (xform.origin - center)
		xform.basis = rot * xform.basis
	return xform


func _physics_process(delta: float) -> void:
	if not _seated or _anchor == null:
		_update_lance(delta)
		if limbs_fall_off and simulator and simulator.is_simulating_physics():
			_check_limb_hits()
		return
	var target := 1.0 if _riding else 0.0
	_ride_blend = move_toward(_ride_blend, target, delta / 0.35)
	ghost.position = ride_offset * smoothstep(0.0, 1.0, _ride_blend)
	global_transform = _anchor_transform(delta)
	_stagger = move_toward(_stagger, 0.0, delta / stagger_recovery)
	if _active:
		# No legs and no hands: nothing left to hold on with.
		if pose_mode == "push" and _legless() and _loose.has("LeftForeArm") and _loose.has("RightForeArm") and _vehicle is DerbyVehicle:
			(_vehicle as DerbyVehicle).take_damage(1000.0, "snag")
			return
		_update_brawl(delta)
		var before := _body_velocities()
		_drive_muscles(delta)
		_push_back(before)
	_update_items(delta)
	_update_lance(delta)
	if limbs_fall_off:
		_check_limb_hits()
		_limb_hit_age += delta
		if _limb_hit_age > 2.0:
			for limb in _limb_hp:
				_limb_hp[limb] = minf(_limb_hp[limb] + limb_regen * delta, limb_health)


## Push every body part toward the ghost's pose by steering its velocity.
func _drive_muscles(delta: float) -> void:
	var cart_vel := Vector3.ZERO
	var cart_spin := Vector3.ZERO
	if _vehicle is RigidBody3D:
		cart_vel = (_vehicle as RigidBody3D).linear_velocity
		cart_spin = (_vehicle as RigidBody3D).angular_velocity
	var strength := muscle * (1.0 - _stagger)
	var gxf := ghost_skeleton.global_transform
	var legs := {}
	# No legs: he just hangs off the handle and gets dragged along.
	var seated_pose := pose_mode != "push"
	var dragging := _legless() and not seated_pose
	var pushing := not seated_pose and not _riding and not dragging and playback.get_current_node() == "push"
	var fly_target := 0.0
	if pushing:
		fly_target = smoothstep(float_speed, float_full_speed, absf(_speed))
		if _nitro and absf(_speed) > 2.0:
			fly_target = 1.0
	_fly = move_toward(_fly, fly_target, delta / (0.35 if fly_target > _fly else 0.6))
	if seated_pose:
		legs = _seat_pose()
	elif goofy_legs and pushing:
		legs = _gait(delta)
	# Whole-body tilt about the hands on the handle: a forward running lean,
	# and when floating, the body swings up behind the cart like a flag.
	var tilt := Transform3D.IDENTITY
	var run := smoothstep(0.8, run_speed, absf(_speed)) if pushing else 0.0
	var effort := _effort() if pushing else 0.0
	var tilt_angle := (run_lean * run + 0.2 * effort) * (1.0 - _fly) + float_angle * _fly
	if dragging:
		tilt_angle = 1.35 # face down, stretched out behind the handle
	if tilt_angle > 0.001 and _hand_ids[0] >= 0 and _hand_ids[1] >= 0:
		var pivot := gxf * ((ghost_skeleton.get_bone_global_pose(_hand_ids[0]).origin + ghost_skeleton.get_bone_global_pose(_hand_ids[1]).origin) * 0.5)
		var rot := Basis(global_basis.x.normalized(), tilt_angle)
		tilt = Transform3D(rot, pivot - rot * pivot)
	# Keep the hips at running height: the lean tilt would otherwise hoist
	# them up and leave his feet pedalling air.
	var hips_pose: Transform3D = legs.get("Hips", ghost_skeleton.get_bone_global_pose(bone_ids["Hips"]))
	var hips_at := gxf * hips_pose.origin
	var lean_rise := (tilt * hips_at).y - hips_at.y
	var lift := Vector3.UP * ((run_hip_lift * run - lean_rise) * (1.0 - _fly))
	for short_name in bones:
		if _loose.has(short_name):
			continue
		var b: PhysicalBone3D = bones[short_name]
		var m: Array = MUSCLES[short_name]
		var pose: Transform3D = legs.get(short_name, ghost_skeleton.get_bone_global_pose(bone_ids[short_name]))
		var want := gxf * pose * b.body_offset
		if not short_name.ends_with("ForeArm"):
			want = tilt * want
			want.origin += lift
			# Floating: cancel most of gravity so he streams out behind.
			if _fly > 0.0:
				b.linear_velocity.y += 9.8 * float_lift * _fly * delta
		var striking := _strike_chain().has(short_name)
		var hand_target := Vector3.ZERO
		if dragging and short_name.contains("Arm"):
			var hid: int = _hand_ids[0] if short_name.begins_with("Left") else _hand_ids[1]
			hand_target = gxf * ghost_skeleton.get_bone_global_pose(hid).origin
		if striking and _strike == "grab" and is_instance_valid(_strike_target):
			want.basis = _aim_basis(_strike_target.bones[_grab_limb].global_position - b.global_position)
		elif striking:
			want.basis = _aim_basis(_strike_dir)
		elif dragging and short_name.contains("Arm"):
			# Arms stretch straight out to the handle.
			want.basis = _aim_basis(hand_target - b.global_position)
		elif absf(_look_yaw) > 0.01 and (short_name == "Head" or short_name == "Spine1"):
			# Glare at the other racer: neck does most of the turning.
			var share := 0.7 if short_name == "Head" else 0.3
			want.basis = Basis(Vector3.UP, _look_yaw * share) * want.basis
		var cur := b.global_transform

		var dq := want.basis.get_rotation_quaternion() * cur.basis.get_rotation_quaternion().inverse()
		if dq.w < 0.0:
			dq = -dq
		var axis := Vector3(dq.x, dq.y, dq.z)
		var spin := Vector3.ZERO
		if axis.length() > 0.00001:
			var angle := 2.0 * acos(clampf(dq.w, -1.0, 1.0))
			spin = (axis.normalized() * angle / delta * 0.35).limit_length(MAX_DRIVE_SPIN)
		var rot_strength: float = 1.0 if striking else strength * m[0]
		if dragging:
			if short_name.contains("Arm"):
				rot_strength = 0.6
			elif short_name == "Hips" or short_name == "Spine1" or short_name == "Head":
				rot_strength = 0.25 # loosely face-down
			else:
				rot_strength *= 0.03 # stumps flop about
		if legs.has(short_name) and short_name != "Hips":
			rot_strength *= 1.0 + 0.4 * maxf(run, effort) # stronger legs when running
		if (short_name == "Head" or short_name == "Spine1") and not dragging:
			# Neck snaps back hard after glaring, and never stays stuck
			# twisted round when there's nobody left to look at.
			var off := 2.0 * acos(clampf(absf(dq.w), 0.0, 1.0))
			if _snap_back > 0.0 or (absf(_look_yaw) < 0.05 and off > 0.35):
				rot_strength = maxf(rot_strength, 0.9)
		b.angular_velocity = b.angular_velocity.lerp(spin + cart_spin, clampf(rot_strength, 0.0, 1.0))

		if legs.has(short_name) and short_name != "Hips":
			# Feet keep up with the cart instead of trailing behind it.
			var rel := b.linear_velocity - cart_vel
			rel.y = 0.0
			b.linear_velocity -= rel * (0.3 * (1.0 - _fly))
		if striking:
			# Fist or foot flies out at the target.
			if _strike == "grab":
				_drive_grab_arm(b, short_name, cart_vel)
			elif _strike_t > STRIKE_WINDUP and (short_name.ends_with("ForeArm") or short_name.ends_with("Foot")):
				b.linear_velocity = b.linear_velocity.lerp(cart_vel + _strike_dir * strike_speed, 0.85)
			continue
		if seated_pose and short_name != "Hips" and not (m[1] > 0.0):
			# Seated racers are held in place on the chair / stretcher.
			var hold_to := want.origin - cur.origin
			var hold_vel := cart_vel + (hold_to / delta * 0.25).limit_length(MAX_DRIVE_SPEED)
			b.linear_velocity = b.linear_velocity.lerp(hold_vel, clampf(seat_hold * (1.0 - _stagger), 0.0, 1.0))
			continue
		if dragging and not short_name.contains("Arm"):
			# Road scrape: his body lags behind the cart and gets towed.
			var h := b.linear_velocity
			var lag := cart_vel * 0.5
			b.linear_velocity = Vector3(lerpf(h.x, lag.x, 0.08), h.y, lerpf(h.z, lag.z, 0.08))
			continue # nothing holding him up any more
		if m[1] > 0.0:
			var pull := hip_pull if short_name == "Hips" else lerpf(grip, 0.6, _fly)
			if dragging:
				pull = 0.85 # white-knuckle grip
			var to := want.origin - cur.origin
			if short_name == "Hips":
				_check_snag(to.length(), delta)
			var vel := cart_vel + (to / delta * 0.25).limit_length(MAX_DRIVE_SPEED)
			b.linear_velocity = b.linear_velocity.lerp(vel, clampf(pull * m[1] * (1.0 - _stagger), 0.0, 1.0))


## Bone velocities before the muscles touch them (for _push_back).
func _body_velocities() -> Dictionary:
	var out := {}
	var chain := _strike_chain()
	for n in bones:
		if not _loose.has(n) and not chain.has(n):
			out[n] = (bones[n] as PhysicalBone3D).linear_velocity
	return out


## Equal and opposite: whatever the muscles did to keep a carried rider in
## the seat, beyond simply keeping up with the ride, kicks the ride back. So
## a racer who rams Mavis shoves the golf cart, not just Mavis. Only sideways
## and fore-aft, and a yaw twist from where it lands (no roll: no flips).
func _push_back(before: Dictionary) -> void:
	var dv := _vehicle as DerbyVehicle
	if dv == null:
		return
	var cart_vel := dv.linear_velocity
	var cart_dv := cart_vel - _prev_cart_vel
	_prev_cart_vel = cart_vel
	if dv.rider_pushback <= 0.0 or dv.on_lift or dv._rider_load(self) <= 0.0:
		return
	var up := dv.global_basis.y
	var j := Vector3.ZERO
	var twist := 0.0
	for n in before:
		var b: PhysicalBone3D = bones[n]
		var d: Vector3 = b.linear_velocity - before[n] - cart_dv
		d -= up * d.dot(up)
		var imp := -d * b.mass * dv.rider_weight_share * dv.rider_pushback
		j += imp
		twist += (b.global_position - dv.global_position).cross(imp).dot(up)
	# Never more than a 0.4 m/s kick per tick: hits land hard, the ride
	# shouldn't teleport.
	j = j.limit_length(dv.mass * 0.4)
	dv.apply_central_impulse(j)
	dv.apply_torque_impulse(up * clampf(twist, -dv.mass * 0.15, dv.mass * 0.15))


## Grab: hands home in on the victim's limb and hang on to it.
func _drive_grab_arm(b: PhysicalBone3D, short_name: String, _cart_vel: Vector3) -> void:
	if not short_name.ends_with("ForeArm") or not is_instance_valid(_strike_target):
		return
	var limb: PhysicalBone3D = _strike_target.bones[_grab_limb]
	var side := 0.12 if short_name.begins_with("Left") else -0.12
	var goal := limb.global_position + global_basis.x * side
	var vel := (goal - b.global_position) * 10.0
	b.linear_velocity = b.linear_velocity.lerp(limb.linear_velocity + vel.limit_length(strike_speed), 0.8)


# --- Goofy legs ---------------------------------------------------------------

## Work out which way each leg joint bends, so +thigh = swing forward and
## +knee = fold the shin back, whatever the rig's bone axes are.
func _calibrate_legs() -> void:
	for side in ["Left", "Right"]:
		for part in ["UpLeg", "Leg", "Foot"]:
			_leg_ids[side + part] = ghost_skeleton.find_bone(BONE_PREFIX + side + part)
		_leg_ids[side + "ToeBase"] = ghost_skeleton.find_bone(BONE_PREFIX + side + "ToeBase")
		for pair in [["UpLeg", "Leg", 1.0], ["Leg", "Foot", -1.0], ["Foot", "ToeBase", -1.0]]:
			var id: int = _leg_ids[side + pair[0]]
			var child: int = _leg_ids[side + pair[1]]
			if id < 0 or child < 0:
				_leg_sign[side + pair[0]] = 1.0
				continue
			var g := ghost_skeleton.get_bone_global_rest(id).basis
			var c := ghost_skeleton.get_bone_rest(child).origin
			var dz := (g * (Basis(Vector3.RIGHT, 0.3) * c)).z - (g * c).z
			_leg_sign[side + pair[0]] = (1.0 if dz > 0.0 else -1.0) * pair[2]


## Skeleton-space poses for hips and legs from a procedural gait.
func _gait(delta: float) -> Dictionary:
	var out := {}
	var hips_id: int = bone_ids["Hips"]
	var hips := ghost_skeleton.get_bone_global_pose(hips_id)
	var s := absf(_speed)
	var effort := _effort()
	var run := maxf(smoothstep(0.8, run_speed, s), effort)
	var moving := clampf(maxf(s / 0.6, effort * 2.0), 0.0, 1.0)
	var freq := clampf(0.6 + s * cadence, 0.6, 3.4) * (1.0 + 0.5 * effort)
	var stride := lerpf(walk_stride, run_stride, run) * moving * (1.0 + 0.3 * effort)
	if _nitro:
		freq *= 1.6
		stride *= 1.35
	var old_phase := _gait_phase
	_gait_phase = fmod(_gait_phase + TAU * freq * delta, TAU * 2.0)
	if int(old_phase / PI) != int(_gait_phase / PI):
		_new_stride()
	# Bouncy hips, a bit more on nitro.
	hips.origin.y += hip_bounce * run * absf(sin(_gait_phase)) * (1.5 if _nitro else 1.0)
	out["Hips"] = hips
	for i in 2:
		var side: String = ["Left", "Right"][i]
		var ph := _gait_phase + PI * i
		var mult: float = _stride_mult[i]
		var swing := sin(ph) * stride * mult
		var lift := maxf(0.0, cos(ph)) # leg travelling forward
		var knee := lerpf(0.15, 0.35, run) + lift * lerpf(0.5, 2.0, run) * mult * moving
		# Butt-kick on the back swing when running flat out.
		knee += maxf(0.0, -cos(ph)) * 0.9 * run * moving
		var ankle := (0.35 * sin(ph + 1.2) + 0.25) * moving
		# Floating: legs trail out straight and flutter like a flag.
		if _fly > 0.0:
			swing = lerpf(swing, 0.25 * sin(ph * 1.5) * mult, _fly)
			knee = lerpf(knee, 0.15 + 0.5 * maxf(0.0, sin(ph * 1.5 + 0.8)), _fly)
			ankle = lerpf(ankle, -0.6, _fly)
		var up_id: int = _leg_ids[side + "UpLeg"]
		var leg_id: int = _leg_ids[side + "Leg"]
		var foot_id: int = _leg_ids[side + "Foot"]
		if up_id < 0 or leg_id < 0 or foot_id < 0:
			continue
		var up := hips * ghost_skeleton.get_bone_rest(up_id) * Transform3D(Basis(Vector3.RIGHT, swing * _leg_sign[side + "UpLeg"]), Vector3.ZERO)
		var leg := up * ghost_skeleton.get_bone_rest(leg_id) * Transform3D(Basis(Vector3.RIGHT, knee * _leg_sign[side + "Leg"]), Vector3.ZERO)
		var foot := leg * ghost_skeleton.get_bone_rest(foot_id) * Transform3D(Basis(Vector3.RIGHT, ankle * _leg_sign[side + "Foot"]), Vector3.ZERO)
		out[side + "UpLeg"] = up
		out[side + "Leg"] = leg
		out[side + "Foot"] = foot
	return out


## Every step gets a slightly different (dumber) stride.
func _new_stride() -> void:
	for i in 2:
		var m := randf_range(1.0 - 0.35 * dumbness, 1.0 + 0.4 * dumbness)
		if randf() < 0.15 * dumbness:
			m = 1.7 # goose step!
		_stride_mult[i] = m


## 0..1: how hard Fred is digging in to speed up.
func _effort() -> float:
	return clampf(_accel / 2.5, 0.0, 1.0) * accel_effort


# --- Limbs coming off ---------------------------------------------------------

func _legless() -> bool:
	return _loose.has("LeftLeg") and _loose.has("RightLeg")


func get_mobility() -> float:
	if pose_mode != "push":
		return 1.0 # the chair / stretcher does the moving
	if _loose.has("LeftForeArm") and _loose.has("RightForeArm"):
		return 0.0 # no hands, no pushing
	if _legless():
		return 0.7 # flailing along, dragged behind the cart
	var m := 1.0
	for side in ["Left", "Right"]:
		if _loose.has(side + "Leg"):
			m -= 0.35
		elif _loose.has(side + "Foot"):
			m -= 0.12
	return maxf(m, 0.0)


func hurt_limbs(amount: float) -> void:
	if not limbs_fall_off or amount <= 0.0:
		return
	var total := 0.0
	for limb in LIMB_WEIGHTS:
		if not _loose.has(limb):
			total += LIMB_WEIGHTS[limb]
	var pick := randf() * total
	for limb in LIMB_WEIGHTS:
		if _loose.has(limb):
			continue
		pick -= LIMB_WEIGHTS[limb]
		if pick <= 0.0:
			damage_limb(limb, amount * crash_limb_share)
			return


func damage_limb(limb: String, amount: float) -> void:
	if _loose.has(limb) or not _limb_hp.has(limb):
		return
	_limb_hp[limb] -= amount
	_limb_hit_age = 0.0
	if _limb_hp[limb] <= 0.0:
		sever(limb)


## Hard hits straight onto an arm or leg hurt it.
func _check_limb_hits() -> void:
	for limb in LIMB_BONES:
		if _loose.has(limb) or not bones.has(limb):
			continue
		var state := PhysicsServer3D.body_get_direct_state(bones[limb].get_rid())
		if state == null:
			continue
		var worst := 0.0
		for i in state.get_contact_count():
			var normal := state.get_contact_local_normal(i)
			# Running and hopping slam his feet into the road all the time;
			# only count the ground once he's flying loose.
			if _seated and absf(normal.y) > 0.7:
				continue
			# Punches and kicks do their damage through the brawl code.
			if state.get_contact_collider_object(i) is PhysicalBone3D:
				continue
			var rel := state.get_contact_local_velocity_at_position(i) - state.get_contact_collider_velocity_at_position(i)
			worst = maxf(worst, absf(rel.dot(normal)))
		if worst > limb_hit_speed:
			damage_limb(limb, (worst - limb_hit_speed) * limb_hit_damage)


## Pop a limb off: free its joint, hide it on the body, show it on its own.
func sever(limb: String) -> void:
	if _loose.has(limb) or not bones.has(limb):
		return
	if _vehicle is DerbyVehicle and (_vehicle as DerbyVehicle).immune_time > 0.0 and (_vehicle as DerbyVehicle).rider == self:
		return # respawn immunity
	var pb: PhysicalBone3D = bones[limb]
	var chain_names: Array = [limb]
	for c in LIMB_CHILDREN.get(limb, []):
		if not _loose.has(c):
			chain_names.append(c)
	for n in chain_names:
		_loose[n] = true
	_severed.append(limb)
	_free_joint(pb)
	# Give the whole chain the same outward lift so the still-connected
	# joints don't soak up the impulse and leave the limb inside the seat.
	if limb in LIMB_BONES:
		var side := global_basis.x.slide(Vector3.UP).normalized()
		if limb.begins_with("Right"):
			side = -side
		var toss := side * randf_range(3.8, 4.8) + Vector3.UP * randf_range(4.2, 5.3) \
				+ side.cross(Vector3.UP) * randf_range(-1.25, 1.25)
		for n in chain_names:
			bones[n].linear_velocity += toss
	else:
		pb.linear_velocity += Vector3(randf_range(-1, 1), randf_range(2.0, 3.5), randf_range(-1, 1))
	if limb == "Spine1":
		# A top half goes flying off the legs.
		var kick := Vector3(randf_range(-2.0, 2.0), 4.5, randf_range(-2.0, 2.0))
		for n in chain_names:
			bones[n].linear_velocity += kick
	pb.angular_velocity += Vector3(randf_range(-8, 8), randf_range(-8, 8), randf_range(-8, 8))
	var vehicle := _vehicle
	get_tree().create_timer(0.25).timeout.connect(func():
		if is_instance_valid(vehicle) and _loose.has(limb):
			for n in chain_names:
				bones[n].remove_collision_exception_with(vehicle)
	)
	_hider.ids.append(skeleton.find_bone(BONE_PREFIX + limb))
	_spawn_severed_limb(chain_names)
	_spawn_pop(pb.global_position)
	Sfx.play("limb_pop", pb.global_position, 3.0)
	# Drip from the cut end of the limb, and from the stump left behind.
	var joint_local := pb.body_offset.affine_inverse().origin
	_spawn_drips(pb, joint_local)
	var stump: PhysicalBone3D = bones.get(STUMP_PARENT.get(limb, ""))
	if stump and not _loose.has(stump.name):
		_spawn_drips(stump, stump.global_transform.affine_inverse() * (pb.global_transform * joint_local))
	if FATAL_CUTS.has(limb):
		sliced = true
		_knock_out()
	limb_lost.emit(limb)


## Knock the racer off their ride for good (until respawn): a fatal cut.
func _knock_out() -> void:
	var v := _vehicle as DerbyVehicle
	if v and _seated:
		if v.rider == self:
			v.eject("sliced", Vector3.ZERO)
		else:
			eject(v.linear_velocity, Vector3.ZERO, Vector3.ZERO)


## Split the racer down the middle: the body is swapped for two frozen
## halves (scripts/characters/body_slab.gd) that fall apart. `normal` is the
## direction across the cut (a saw blade's axis); it's made level first.
func slice_vertical(normal: Vector3) -> void:
	if sliced or not bones.has("Hips"):
		return
	if _vehicle is DerbyVehicle and (_vehicle as DerbyVehicle).immune_time > 0.0 and _seated:
		return # respawn immunity
	normal.y = 0.0
	if normal.length() < 0.01:
		normal = bones["Hips"].global_basis.x
		normal.y = 0.0
	normal = normal.normalized()
	sliced = true
	_knock_out()
	var at: Vector3 = (bones["Hips"].global_position + bones["Spine1"].global_position) * 0.5
	var vel: Vector3 = bones["Hips"].linear_velocity
	var points: Array = []
	for n in bones:
		if not _loose.has(n):
			points.append(bones[n].global_position)
	var parent := get_tree().current_scene if get_tree().current_scene else get_tree().root
	for side in [1.0, -1.0]:
		var keep: Vector3 = normal * side
		var slab: RigidBody3D = BODY_SLAB.create(model, skeleton, at, keep, _body_mat, tint, points)
		parent.add_child(slab)
		slab.linear_velocity = vel * 0.6 + keep * 1.1 + Vector3.UP * 0.6
		# Topple outward, away from the cut.
		slab.angular_velocity = keep.cross(Vector3.UP) * -3.0
		_slabs.append(slab)
		_spawn_drips(slab, Vector3(0, 0.25, 0))
		_spawn_drips(slab, Vector3(0, -0.2, 0))
	# Hide the real body and keep it out of everyone's way.
	model.visible = false
	for n in bones:
		var pb: PhysicalBone3D = bones[n]
		_bone_layers[n] = [pb.collision_layer, pb.collision_mask]
		pb.collision_layer = 0
		pb.collision_mask = GameManager.LAYER_WORLD
	_spawn_pop(at)
	_spawn_pop(at + Vector3.UP * 0.4)
	Sfx.play("slice", at, 4.0, 0.05)
	Sfx.play("limb_pop", at, 3.0)
	limb_lost.emit("Half")


## Put a split racer back together (on respawn).
func _unslice() -> void:
	for slab in _slabs:
		if is_instance_valid(slab):
			slab.queue_free()
	_slabs.clear()
	model.visible = true
	for n in _bone_layers:
		bones[n].collision_layer = _bone_layers[n][0]
		bones[n].collision_mask = _bone_layers[n][1]
	_bone_layers.clear()
	sliced = false


## Cut a bone loose. (Godot leaves the old joint in place for
## JOINT_TYPE_NONE, so use a 6DOF joint with every axis unlocked instead.)
func _free_joint(pb: PhysicalBone3D) -> void:
	pb.joint_type = PhysicalBone3D.JOINT_TYPE_6DOF
	for axis in ["x", "y", "z"]:
		pb.set("joint_constraints/%s/linear_limit_enabled" % axis, false)
		pb.set("joint_constraints/%s/angular_limit_enabled" % axis, false)
		pb.set("joint_constraints/%s/linear_spring_enabled" % axis, false)
		pb.set("joint_constraints/%s/angular_spring_enabled" % axis, false)


func _spawn_severed_limb(chain_names: Array) -> void:
	var copy := SeveredLimb.new()
	copy.name = "Severed" + chain_names[0]
	add_child(copy)
	copy.top_level = true
	var mesh_root: Node3D = load(model.scene_file_path).instantiate()
	copy.add_child(mesh_root)
	var sk: Skeleton3D = mesh_root.find_children("*", "Skeleton3D", true, false)[0]
	for ap in mesh_root.find_children("*", "AnimationPlayer", true, false):
		ap.queue_free()
	for mesh: MeshInstance3D in mesh_root.find_children("*", "MeshInstance3D", true, false):
		mesh.extra_cull_margin = 16.0
		if _body_mat:
			mesh.material_override = _body_mat
		if tint.a > 0.0:
			var overlay := StandardMaterial3D.new()
			overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			overlay.albedo_color = tint
			mesh.material_overlay = overlay
	# Cut the limb free from the rest of the copy, then shrink the rest away.
	var root_id := sk.find_bone(BONE_PREFIX + chain_names[0])
	sk.set_bone_parent(root_id, -1)
	for i in sk.get_bone_count():
		if sk.get_bone_parent(i) == -1 and i != root_id:
			copy.hidden_roots.append(i)
	# Bits of this limb that already came off on their own stay hidden.
	for other in _severed:
		if other != chain_names[0] and LIMB_CHILDREN.get(chain_names[0], []).has(other):
			sk.set_bone_pose_scale(sk.find_bone(BONE_PREFIX + other), Vector3.ONE * 0.0001)
	copy.skel = sk
	for n in chain_names:
		copy.chain.append([sk.find_bone(BONE_PREFIX + n), bones[n]])
	# The copy stays put in the world; only its limb bones move.
	copy.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	copy.global_transform = Transform3D.IDENTITY
	mesh_root.global_transform = model.global_transform
	copy._process(0.0)
	_severed_limbs.append(copy)


func _spawn_drips(body: Node3D, local_pos: Vector3) -> void:
	var fx := CPUParticles3D.new()
	body.add_child(fx)
	fx.position = local_pos
	fx.local_coords = false
	fx.amount = 40
	fx.lifetime = 0.9
	fx.direction = Vector3.DOWN
	fx.spread = 35.0
	fx.initial_velocity_min = 0.2
	fx.initial_velocity_max = 1.2
	fx.gravity = Vector3(0, -9.8, 0)
	fx.scale_amount_min = 0.6
	fx.scale_amount_max = 1.3
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(1, 0.3))
	fx.scale_amount_curve = curve
	var drop := SphereMesh.new()
	drop.radius = 0.018
	drop.height = 0.05
	drop.radial_segments = 6
	drop.rings = 3
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.75, 0.02, 0.02)
	mat.roughness = 0.2
	mat.metallic_specular = 0.8
	drop.material = mat
	fx.mesh = drop
	fx.emitting = true
	_drips.append(fx)
	# Dry up after a while (shrinking to a trickle first).
	var tw := fx.create_tween()
	tw.tween_interval(drip_seconds * 0.6)
	tw.tween_property(fx, "scale_amount_max", 0.35, drip_seconds * 0.4)
	tw.parallel().tween_property(fx, "scale_amount_min", 0.15, drip_seconds * 0.4)
	tw.tween_callback(func(): fx.emitting = false)
	tw.tween_interval(fx.lifetime + 0.2)
	tw.tween_callback(fx.queue_free)


## Node to point the camera at when a limb comes off.
func get_limb_node(limb: String) -> Node3D:
	if limb == "Half":
		return _slabs[0] if not _slabs.is_empty() else bones.get("Hips")
	return bones.get(limb)


# --- Brawling -----------------------------------------------------------------

func _strike_chain() -> Array:
	match _strike:
		"punch", "throw":
			return [_strike_side + "Arm", _strike_side + "ForeArm"]
		"kick":
			return [_strike_side + "UpLeg", _strike_side + "Leg", _strike_side + "Foot"]
		"grab":
			return ["LeftArm", "LeftForeArm", "RightArm", "RightForeArm"]
	return []


## Body orientation that points a bone (its body -Z) along dir.
func _aim_basis(dir: Vector3) -> Basis:
	var up := Vector3.UP if absf(dir.normalized().dot(Vector3.UP)) < 0.95 else global_basis.z
	return Basis.looking_at(dir, up)


func _update_brawl(delta: float) -> void:
	_attack_cd -= delta
	_throw_cd -= delta
	_update_glare(delta)
	if _strike == "throw":
		_update_throw(delta)
		return
	if _strike == "grab":
		_update_grab(delta)
		return
	if _strike != "":
		var was_winding := _strike_t < STRIKE_WINDUP
		_strike_t += delta / (strike_time * (0.7 if prune_time > 0.0 else 1.0))
		var chain := _strike_chain()
		if _strike_t >= 1.0 or not is_instance_valid(_strike_target) or chain.any(func(n): return _loose.has(n)):
			_strike = ""
			_attack_cd = _next_cooldown()
			return
		var target_bone := "Head" if _strike == "punch" else "Hips"
		if _lancing():
			target_bone = "Spine1"
		var root_pos: Vector3 = bones[chain[0]].global_position
		var aim: Vector3 = _strike_target.bones[target_bone].global_position - root_pos
		if _strike_t < STRIKE_WINDUP:
			# Wind up: cock the arm or leg back first.
			var side_dir := global_basis.x * (1.0 if _strike_side == "Left" else -1.0)
			_strike_dir = (-global_basis.z + side_dir * 0.3 + Vector3.DOWN * (0.6 if _strike == "kick" else 0.0)).normalized()
		else:
			_strike_dir = aim.normalized()
			if was_winding:
				_lunge(aim)
			if not _strike_hit:
				_try_land_hit()
		return
	if not auto_attack or _attack_cd > 0.0 or _stagger > 0.5:
		return
	var dv := _vehicle as DerbyVehicle
	if dv and (dv.locked or dv.finished):
		return # no fighting on the start line or after the finish
	var hips: Vector3 = bones["Hips"].global_position
	var best: FredDriver
	var best_d := attack_range * (1.7 if chainsaw_time > 0.0 else 1.0)
	if _lance_ready():
		best_d = maxf(best_d, lance_range)
	for d in get_tree().get_nodes_in_group("derby_drivers"):
		if d == self or not d is FredDriver or not d.is_seated() or d._vehicle == _vehicle:
			continue
		var dist: float = d.bones["Hips"].global_position.distance_to(hips)
		if dist < best_d:
			if strike_side_only != "":
				var lx: float = (global_basis.inverse() * (d.bones["Hips"].global_position - hips)).x
				if (lx > 0.0) != (strike_side_only == "Left"):
					continue
			best = d
			best_d = dist
	if best == null or not can_punch and not can_kick:
		if can_throw and _throw_cd <= 0.0 and throw_scene:
			_start_throw(hips)
		return
	var local: Vector3 = global_basis.inverse() * (best.bones["Hips"].global_position - hips)
	_strike_side = "Left" if local.x > 0.0 else "Right"
	if _lance_ready() and (best_d > attack_range or randf() < 0.6):
		# Couch the IV pole and charge.
		_strike = "punch"
		_strike_side = "Right"
		Sfx.play("swing", hips, -3.0, 0.1)
		_strike_t = 0.0
		_strike_target = best
		_strike_hit = false
		return
	var options: Array[String] = []
	if can_punch and not _loose.has(_strike_side + "ForeArm") and not _loose.has(_strike_side + "Arm"):
		options.append("punch")
	if can_kick and not _riding and not _loose.has(_strike_side + "Leg") and not _loose.has(_strike_side + "Foot") and not _loose.has(_strike_side + "UpLeg"):
		options.append("kick")
	if options.is_empty():
		return
	if can_grab and best_d < attack_range and _arms_free() and randf() < grab_chance:
		_start_grab(best)
		return
	if options.size() == 2:
		_strike = "kick" if randf() < kick_chance else "punch"
	else:
		_strike = options[0]
	Sfx.play("swing", bones["Hips"].global_position, -6.0, 0.15)
	_strike_t = 0.0
	_strike_target = best
	_strike_hit = false


## Seconds until the next swing: halved while Prune Juice is working.
func _next_cooldown() -> float:
	return attack_cooldown * randf_range(0.8, 1.5) * (0.5 if prune_time > 0.0 else 1.0)


func _arms_free() -> bool:
	for n in ["LeftArm", "LeftForeArm", "RightArm", "RightForeArm"]:
		if _loose.has(n):
			return false
	return true


# --- Grabbing (Stan) ------------------------------------------------------------

## Clamp both hands onto the victim's nearest arm or leg.
func _start_grab(target: FredDriver) -> void:
	var hips: Vector3 = bones["Hips"].global_position
	var best := ""
	var best_d := INF
	for limb in ["LeftForeArm", "RightForeArm", "LeftArm", "RightArm", "LeftLeg", "RightLeg", "LeftUpLeg", "RightUpLeg"]:
		if target._loose.has(limb) or not target.bones.has(limb):
			continue
		var d: float = target.bones[limb].global_position.distance_to(hips)
		if d < best_d:
			best = limb
			best_d = d
	if best == "":
		return
	_strike = "grab"
	_strike_t = 0.0
	_strike_target = target
	_strike_hit = false
	_grab_limb = best
	_grab_latched = false
	Sfx.play("swing", hips, -3.0, 0.1)


func _update_grab(delta: float) -> void:
	_strike_t += delta / grab_time
	var t := _strike_target
	var done := _strike_t >= 1.0 or not is_instance_valid(t) or not _arms_free()
	if not done and (t._loose.has(_grab_limb) or not t.is_seated()):
		done = true # got it (or they're gone)
	if not done and t.bones[_grab_limb].global_position.distance_to(bones["Hips"].global_position) > attack_range * 1.6:
		done = true # they drove off
	if done:
		_strike = ""
		_grab_latched = false
		_attack_cd = _next_cooldown()
		return
	var limb: PhysicalBone3D = t.bones[_grab_limb]
	_strike_dir = (limb.global_position - bones["Spine1"].global_position).normalized()
	if _strike_t < 0.12:
		return # reaching out
	var hands_on := 0
	for side in ["Left", "Right"]:
		if bones[side + "ForeArm"].global_position.distance_to(limb.global_position) < 0.6:
			hands_on += 1
	if hands_on == 0:
		return
	if not _grab_latched:
		_grab_latched = true
		t.note_hit_by(self)
		if t.absorb_hit():
			_strike_t = 1.0 # painkillers: slips free
			return
		Sfx.play("punch", limb.global_position, -2.0, 0.1)
	# Yank and twist: the limb is pulled toward Stan and takes damage.
	var pull: Vector3 = bones["Spine1"].global_position - limb.global_position
	pull.y = maxf(pull.y, 0.0)
	limb.linear_velocity += pull.normalized() * 14.0 * delta * hands_on
	limb.angular_velocity += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 30.0 * delta
	t.stagger(0.6 * delta)
	t.damage_limb(_grab_limb, grab_damage * (0.5 * hands_on) * delta)


# --- Throwing (Gail's soup cans) ------------------------------------------------

func _start_throw(hips: Vector3) -> void:
	var best: FredDriver
	var best_d := throw_range.y
	for d in get_tree().get_nodes_in_group("derby_drivers"):
		if d == self or not d is FredDriver or not d.is_seated() or d._vehicle == _vehicle:
			continue
		var dist: float = d.bones["Hips"].global_position.distance_to(hips)
		if dist >= throw_range.x and dist < best_d:
			best = d
			best_d = dist
	if best == null:
		return
	var local: Vector3 = global_basis.inverse() * (best.bones["Hips"].global_position - hips)
	_strike_side = "Left" if local.x > 0.0 else "Right"
	if _loose.has(_strike_side + "ForeArm") or _loose.has(_strike_side + "Arm"):
		_strike_side = "Right" if _strike_side == "Left" else "Left"
		if _loose.has(_strike_side + "ForeArm") or _loose.has(_strike_side + "Arm"):
			return
	_strike = "throw"
	_strike_t = 0.0
	_strike_target = best
	_strike_hit = false


func _update_throw(delta: float) -> void:
	var was_winding := _strike_t < STRIKE_WINDUP
	_strike_t += delta / throw_time
	if _strike_t >= 1.0 or not is_instance_valid(_strike_target) or _strike_chain().any(func(n): return _loose.has(n)):
		_strike = ""
		_throw_cd = throw_cooldown * randf_range(0.8, 1.4)
		return
	var side_dir := global_basis.x * (1.0 if _strike_side == "Left" else -1.0)
	var to: Vector3 = _strike_target.bones["Hips"].global_position - bones["Hips"].global_position
	if _strike_t < STRIKE_WINDUP:
		# Arm cocked back over the shoulder.
		_strike_dir = (-global_basis.z * 0.6 + Vector3.UP + side_dir * 0.25).normalized()
	else:
		# Overarm fling toward the target.
		_strike_dir = (to.normalized() + Vector3.UP * 0.35).normalized()
		if was_winding:
			_release_throw()


func _release_throw() -> void:
	_strike_hit = true
	var hand: PhysicalBone3D = bones[_strike_side + "ForeArm"]
	var from := hand.global_position + _strike_dir * 0.25
	var target: FredDriver = _strike_target
	var aim_at: Vector3 = target.bones["Spine1"].global_position
	# Lead the target a little.
	var tv := target._vehicle as RigidBody3D
	var dist := from.distance_to(aim_at)
	# A big lazy lob: hangs in the air long enough to see it coming. It homes
	# in on the target (SoupCan._home) but a sharp swerve still dodges it.
	var flight := clampf(dist / 9.0, 0.55, 1.4)
	if tv:
		aim_at += tv.linear_velocity * flight * 0.5
	var g := 9.8
	var vel := (aim_at - from) / flight + Vector3.UP * (0.5 * g * flight)
	var item := throw_scene.instantiate() as RigidBody3D
	var parent := get_tree().current_scene if get_tree().current_scene else get_tree().root
	parent.add_child(item)
	item.global_position = from
	item.linear_velocity = vel
	item.angular_velocity = Vector3(randf_range(-15, 15), randf_range(-5, 5), randf_range(-15, 15))
	if item.has_method("setup"):
		item.setup(self, throw_damage)
	if "target" in item:
		item.target = target
	Sfx.play("swing", from, -4.0, 0.2)


## The whole vehicle jolts toward whoever is being hit, mostly sideways.
func _lunge(aim: Vector3) -> void:
	var dv := _vehicle as DerbyVehicle
	if dv == null or strike_lunge <= 0.0:
		return
	var right := dv.global_basis.x
	var fwd := dv.global_basis.z
	var side := aim.dot(right)
	var ahead := aim.dot(fwd)
	var dir := right * side + fwd * ahead * 0.35
	dir.y = 0.0
	if dir.length_squared() < 0.0001:
		return
	dv.apply_central_impulse(dir.normalized() * dv.mass * strike_lunge)
	# A little roll into the swing sells it.
	dv.apply_torque_impulse(fwd * signf(side) * dv.mass * 0.25)


## Turn the head toward whoever Fred is hitting, else the closest racer.
func _update_glare(delta: float) -> void:
	var target: FredDriver = _strike_target if _strike != "" and is_instance_valid(_strike_target) else null
	if _glance < 0.0:
		_glance = minf(_glance + delta, 0.0)
	if target == null and _glance >= 0.0:
		var hips: Vector3 = bones["Hips"].global_position
		var best_d := glare_range
		for d in get_tree().get_nodes_in_group("derby_drivers"):
			if d == self or not d is FredDriver or not d.is_seated() or d._vehicle == _vehicle:
				continue
			var dist: float = d.bones["Hips"].global_position.distance_to(hips)
			if dist < best_d:
				target = d
				best_d = dist
	var want := 0.0
	var limit := deg_to_rad(max_look_angle)
	if target:
		var to: Vector3 = target.bones["Head"].global_position - bones["Head"].global_position
		to.y = 0.0
		var fwd := global_basis.z
		fwd.y = 0.0
		if to.length_squared() > 0.0001 and fwd.length_squared() > 0.0001:
			want = fwd.signed_angle_to(to, Vector3.UP)
		# Right behind: stay over the shoulder we're already looking over
		# instead of flipping between left and right.
		if absf(want) > limit:
			var side := signf(_look_yaw) if absf(_look_yaw) > 0.2 else signf(want)
			want = side * limit
		if _strike == "":
			_glance += delta
			if _glance > glance_time:
				_glance = -glance_cooldown # seen enough: eyes on the road
		_look_linger = look_linger
		_look_yaw = lerpf(_look_yaw, want, 1.0 - exp(-8.0 * delta))
	else:
		if _glance > 0.0:
			_glance = 0.0
		_look_linger -= delta
		if _look_linger <= 0.0:
			# Nobody around: snap the head back to the front.
			if absf(_look_yaw) > 0.05:
				_snap_back = 0.6
			_look_yaw = lerpf(_look_yaw, 0.0, 1.0 - exp(-14.0 * delta))
	_look_yaw = clampf(_look_yaw, -limit, limit)
	_snap_back = maxf(_snap_back - delta, 0.0)


func _try_land_hit() -> void:
	var end_name := _strike_side + ("ForeArm" if _strike == "punch" else "Foot")
	var end_body: PhysicalBone3D = bones[end_name]
	var sawing := chainsaw_time > 0.0 and _strike == "punch"
	var lancing := _lancing()
	# The chainsaw cane reaches a good bit further than a fist, the IV pole
	# further still.
	var reach := 0.75 if sawing else (lance_reach if lancing else strike_reach)
	var tip := end_body.global_position + _strike_dir * reach
	var hit_name := ""
	var hit_d := 0.5 if sawing else (0.65 if lancing else 0.35)
	for n in _strike_target.bones:
		if _strike_target._loose.has(n):
			continue
		var dist: float = _strike_target.bones[n].global_position.distance_to(tip)
		if dist < hit_d:
			hit_name = n
			hit_d = dist
	if hit_name == "":
		return
	_strike_hit = true
	_strike_target.note_hit_by(self)
	var victim := _strike_target._vehicle as DerbyVehicle
	# Painkillers belong to the whole ride: a hit on a passenger (Mavis)
	# uses up the driver's shield too.
	var shared_shield := victim != null and victim.rider != _strike_target and victim.rider is FredDriver and (victim.rider as FredDriver).absorb_hit()
	if _strike_target.absorb_hit() or shared_shield:
		return # painkillers soaked it up
	Sfx.play(_strike, end_body.global_position, 1.0, 0.12)
	if sawing:
		Sfx.play("saw_cut", end_body.global_position, 0.0, 0.1)
		var limb := hit_name if LIMB_BONES.has(hit_name) else ""
		# A torso hit can take them clean in half at the waist, a head hit
		# can take the head.
		if hit_name == "Head" and randf() < saw_head_chance:
			limb = "Head"
		elif (hit_name == "Spine1" or hit_name == "Hips") and randf() < saw_waist_chance:
			limb = "Spine1"
		if limb == "":
			var left := LIMB_BONES.filter(func(n): return not _strike_target._loose.has(n))
			limb = left.pick_random() if not left.is_empty() else ""
		if limb != "":
			_strike_target.sever(limb)
	var flat := _strike_dir
	flat.y = 0.0
	flat = flat.normalized()
	var victim_body: PhysicalBone3D = _strike_target.bones[hit_name]
	victim_body.linear_velocity += _strike_dir * (13.0 if lancing else 8.0)
	if victim:
		var shove := (3.0 if lancing else 1.8) * (kick_shove if _strike == "kick" else 1.0)
		victim.apply_central_impulse(flat * victim.mass * shove + (Vector3.UP * victim.mass * 0.4 * (kick_shove - 1.0) if _strike == "kick" and kick_shove > 1.0 else Vector3.ZERO))
		var dmg := punch_damage if _strike == "punch" else kick_damage
		if lancing:
			dmg *= 1.3
			Sfx.play("can_clank", end_body.global_position, 0.0, 0.1)
		victim.take_damage(dmg, "lance" if lancing else _strike)
	if LIMB_BONES.has(hit_name):
		_strike_target.damage_limb(hit_name, strike_limb_damage)


func _spawn_pop(at: Vector3) -> void:
	var fx := CPUParticles3D.new()
	var parent := get_tree().current_scene if get_tree().current_scene else get_tree().root
	parent.add_child(fx)
	fx.global_position = at
	fx.one_shot = true
	fx.explosiveness = 1.0
	fx.amount = 40
	fx.lifetime = 0.7
	fx.direction = Vector3.UP
	fx.spread = 80.0
	fx.initial_velocity_min = 2.0
	fx.initial_velocity_max = 5.0
	fx.gravity = Vector3(0, -12, 0)
	fx.scale_amount_min = 0.5
	fx.scale_amount_max = 1.2
	var box := BoxMesh.new()
	box.size = Vector3.ONE * 0.05
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.85, 0.1, 0.1)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	box.material = mat
	fx.mesh = box
	fx.emitting = true
	get_tree().create_timer(1.5).timeout.connect(fx.queue_free)


func _reset_limbs() -> void:
	for limb in LIMB_BONES:
		_limb_hp[limb] = limb_health


## Put every limb back (on respawn).
func _reattach_limbs() -> void:
	for d in _drips:
		if is_instance_valid(d):
			d.queue_free()
	_drips.clear()
	for copy in _severed_limbs:
		copy.queue_free()
	_severed_limbs.clear()
	for limb in _severed:
		var id := skeleton.find_bone(BONE_PREFIX + limb)
		skeleton.set_bone_pose_scale(id, Vector3.ONE)
	_hider.ids.clear()
	for limb in _severed:
		_configure_joint(bones[limb], RAGDOLL[limb])
	_severed.clear()
	_loose.clear()
	_unslice()
	_reset_limbs()


func _check_snag(error: float, delta: float) -> void:
	if error > snag_distance + 0.6 * _fly:
		_snag_time += delta
		if _snag_time > 0.25 and _vehicle is DerbyVehicle:
			(_vehicle as DerbyVehicle).take_damage(1000.0, "snag")
	else:
		_snag_time = 0.0


# --- Animation ----------------------------------------------------------------

func _setup_animations() -> void:
	for anim_name in ["PushIdle", "LeanLeft", "LeanRight", "RideCart", "RideLeanLeft", "RideLeanRight", "Run", "Victory"]:
		if anim_player.has_animation(anim_name):
			anim_player.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR

	# push: 2D blend, x = steer (+1 = left), y = how fast he's running.
	var push_space := AnimationNodeBlendSpace2D.new()
	push_space.min_space = Vector2(-1, 0)
	push_space.max_space = Vector2(1, 1)
	push_space.add_blend_point(_clip("PushIdle"), Vector2(0, 0))
	push_space.add_blend_point(_clip("PushIdle"), Vector2(-1, 0))
	push_space.add_blend_point(_clip("PushIdle"), Vector2(1, 0))
	push_space.add_blend_point(_clip("LeanLeft"), Vector2(1, 1))
	push_space.add_blend_point(_clip("LeanRight"), Vector2(-1, 1))
	var push := AnimationNodeBlendTree.new()
	push.add_node("blend", push_space, Vector2(0, 0))
	push.add_node("scale", AnimationNodeTimeScale.new(), Vector2(200, 0))
	push.connect_node("scale", 0, "blend")
	push.connect_node("output", 0, "scale")

	var ride := AnimationNodeBlendSpace1D.new()
	ride.min_space = -1.0
	ride.max_space = 1.0
	ride.add_blend_point(_clip("RideLeanRight"), -1.0)
	ride.add_blend_point(_clip("RideCart"), 0.0)
	ride.add_blend_point(_clip("RideLeanLeft"), 1.0)

	var sm := AnimationNodeStateMachine.new()
	sm.add_node("push", push)
	sm.add_node("hop_on", _clip("HopOn"))
	sm.add_node("ride", ride)
	sm.add_node("hop_off", _clip("HopOff"))
	sm.add_node("victory", _clip("Victory"))
	_link(sm, "push", "hop_on", false)
	_link(sm, "hop_on", "ride", true)
	_link(sm, "ride", "hop_off", false)
	_link(sm, "hop_off", "push", true)
	_link(sm, "push", "victory", false)
	_link(sm, "ride", "victory", false)
	_link(sm, "hop_on", "victory", false)
	_link(sm, "hop_off", "victory", false)

	anim_tree = AnimationTree.new()
	anim_tree.name = "AnimationTree"
	ghost.add_child(anim_tree)
	anim_tree.anim_player = anim_tree.get_path_to(anim_player)
	anim_tree.tree_root = sm
	anim_tree.active = true
	playback = anim_tree.get("parameters/playback")
	playback.start("push")


func _clip(anim_name: String) -> AnimationNodeAnimation:
	var n := AnimationNodeAnimation.new()
	n.animation = anim_name
	return n


func _link(sm: AnimationNodeStateMachine, from: String, to: String, at_end: bool) -> void:
	var t := AnimationNodeStateMachineTransition.new()
	t.xfade_time = 0.12 if at_end else 0.2
	if at_end:
		t.switch_mode = AnimationNodeStateMachineTransition.SWITCH_MODE_AT_END
		t.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO
	sm.add_transition(from, to, t)


# --- Ragdoll -----------------------------------------------------------------

func _build_ragdoll() -> void:
	simulator = PhysicalBoneSimulator3D.new()
	simulator.name = "Ragdoll"
	skeleton.add_child(simulator)
	var mat := PhysicsMaterial.new()
	mat.friction = 0.8
	mat.bounce = 0.1
	for short_name in RAGDOLL:
		var spec: Array = RAGDOLL[short_name]
		var bone_id := skeleton.find_bone(BONE_PREFIX + short_name)
		var child_id := skeleton.find_bone(BONE_PREFIX + spec[0])
		if bone_id < 0 or child_id < 0:
			push_warning("Fred ragdoll: missing bone %s or %s" % [short_name, spec[0]])
			continue
		var to_child := (skeleton.get_bone_global_rest(bone_id).affine_inverse() * skeleton.get_bone_global_rest(child_id)).origin
		var length := to_child.length()
		var radius: float = spec[1]
		var up := Vector3.UP if not Vector3.UP.cross(to_child).is_zero_approx() else Vector3.BACK
		var body_xform := Transform3D(Basis.looking_at(to_child, up), Vector3.ZERO)
		body_xform.origin = body_xform.basis * Vector3(0, 0, -length * 0.5)

		var pb := PhysicalBone3D.new()
		pb.name = short_name
		var shape := CollisionShape3D.new()
		var capsule := CapsuleShape3D.new()
		capsule.radius = radius
		capsule.height = maxf(length, radius * 2.0 + 0.01)
		shape.shape = capsule
		shape.transform = Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, -1, 0)), Vector3.ZERO)
		pb.add_child(shape)
		simulator.add_child(pb)
		pb.bone_name = BONE_PREFIX + short_name
		pb.body_offset = body_xform
		pb.joint_offset = Transform3D(Basis.IDENTITY, Vector3(0, 0, length * 0.5))
		# Twist axis (joint X) along the bone, hinge axis (joint Z) = bone X.
		pb.joint_rotation = Vector3(0, PI * 0.5, 0)
		pb.mass = maxf(total_mass * spec[3], 0.5)
		pb.friction = mat.friction
		pb.bounce = mat.bounce
		pb.linear_damp = 0.1
		pb.angular_damp = 1.0
		pb.collision_layer = GameManager.LAYER_RIDERS
		pb.collision_mask = GameManager.LAYER_WORLD | GameManager.LAYER_VEHICLES | GameManager.LAYER_PROPS | GameManager.LAYER_RIDERS
		pb.can_sleep = false
		_configure_joint(pb, spec)
		if short_name.ends_with("Foot") or short_name.ends_with("Leg") and not short_name.ends_with("UpLeg"):
			pb.friction = foot_friction
		bones[short_name] = pb
		bone_ids[short_name] = bone_id

	# Limbs never collide with each other; keeps the ragdoll from exploding.
	var list := bones.values()
	for i in list.size():
		for j in range(i + 1, list.size()):
			list[i].add_collision_exception_with(list[j])


func _configure_joint(pb: PhysicalBone3D, spec: Array) -> void:
	match spec[2]:
		"cone":
			pb.joint_type = PhysicalBone3D.JOINT_TYPE_CONE
			pb.set("joint_constraints/swing_span", float(spec[4]))
			pb.set("joint_constraints/twist_span", float(spec[5]))
		"hinge":
			pb.joint_type = PhysicalBone3D.JOINT_TYPE_HINGE
			pb.set("joint_constraints/angular_limit_enabled", true)
			pb.set("joint_constraints/angular_limit_lower", float(spec[4]))
			pb.set("joint_constraints/angular_limit_upper", float(spec[5]))
		_:
			pb.joint_type = PhysicalBone3D.JOINT_TYPE_NONE


func _apply_look() -> void:
	if hat_scene:
		var attach := BoneAttachment3D.new()
		attach.bone_name = BONE_PREFIX + "Head"
		skeleton.add_child(attach)
		var hat := hat_scene.instantiate() as Node3D
		attach.add_child(hat)
		hat.position = hat_offset
		hat.scale = Vector3.ONE * hat_scale
		var foil := StandardMaterial3D.new()
		foil.albedo_color = Color(0.85, 0.86, 0.9)
		foil.metallic = 1.0
		foil.roughness = 0.35
		for m in hat.find_children("*", "MeshInstance3D", true, false):
			m.material_override = foil
	if body_color.a > 0.0:
		_body_mat = StandardMaterial3D.new()
		_body_mat.albedo_color = body_color
		_body_mat.roughness = 0.85
		for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			mesh.material_override = _body_mat
	if accessory != "":
		var attach := BoneAttachment3D.new()
		attach.bone_name = BONE_PREFIX + "Head"
		skeleton.add_child(attach)
		attach.add_child(_build_accessory())
	if body_cast:
		_build_body_cast()
	if iv_lance:
		_build_iv_lance()
	if tint.a > 0.0:
		var overlay := StandardMaterial3D.new()
		overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		overlay.albedo_color = tint
		for mesh in model.find_children("*", "MeshInstance3D", true, false):
			mesh.material_overlay = overlay
	if nametag != "":
		var label := Label3D.new()
		label.text = nametag
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.font_size = 30
		label.outline_size = 9
		label.pixel_size = 0.0035
		label.visibility_range_begin = 2.6
		label.visibility_range_end = 20.0
		label.position = Vector3(0, 0.35, 0)
		var attach := BoneAttachment3D.new()
		attach.bone_name = BONE_PREFIX + "Head"
		skeleton.add_child(attach)
		attach.add_child(label)



## Plaster casts on every limb, a torso wrap and a neck brace. Bits on a limb
## go with it when it comes off.
const CAST_PARTS := {
	# bone: [child bone, radius, start (0-1 along), end]
	"Spine": ["Spine1", 0.17, -0.2, 1.1],
	"Spine1": ["Spine2", 0.175, 0.0, 1.1],
	"Spine2": ["Neck", 0.165, 0.0, 0.85],
	"Neck": ["Head", 0.075, 0.0, 0.9],
	"LeftArm": ["LeftForeArm", 0.06, 0.08, 1.0],
	"LeftForeArm": ["LeftHand", 0.055, 0.0, 0.92],
	"RightArm": ["RightForeArm", 0.06, 0.08, 1.0],
	"RightForeArm": ["RightHand", 0.055, 0.0, 0.92],
	"LeftUpLeg": ["LeftLeg", 0.09, 0.05, 1.0],
	"LeftLeg": ["LeftFoot", 0.07, 0.0, 1.0],
	"RightUpLeg": ["RightLeg", 0.09, 0.05, 1.0],
	"RightLeg": ["RightFoot", 0.07, 0.0, 1.0],
}


func _build_body_cast() -> void:
	var plaster := StandardMaterial3D.new()
	plaster.albedo_color = Color(1.0, 0.97, 0.9)
	plaster.roughness = 1.0
	var ink := StandardMaterial3D.new()
	ink.albedo_color = Color(0.1, 0.15, 0.55)
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.75, 0.08, 0.08)
	for bone in CAST_PARTS:
		var spec: Array = CAST_PARTS[bone]
		var id := skeleton.find_bone(BONE_PREFIX + bone)
		var child := skeleton.find_bone(BONE_PREFIX + spec[0])
		if id < 0 or child < 0:
			continue
		var along := skeleton.get_bone_rest(child).origin
		var length := along.length()
		if length < 0.01:
			continue
		var attach := BoneAttachment3D.new()
		attach.bone_name = BONE_PREFIX + bone
		skeleton.add_child(attach)
		var r: float = spec[1]
		var a: float = spec[2]
		var b: float = spec[3]
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = r * (1.15 if bone == "Neck" else 0.92)
		cm.bottom_radius = r
		cm.height = length * (b - a)
		cm.radial_segments = 12
		mi.mesh = cm
		mi.material_override = plaster
		var q := Quaternion(Vector3.UP, along.normalized())
		mi.transform = Transform3D(Basis(q), along * (a + b) * 0.5)
		attach.add_child(mi)
		# Lumpy rims where the wrap starts and stops.
		for end in [a, b]:
			var rim := MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = r * 0.92
			tm.outer_radius = r * 1.08
			rim.mesh = tm
			rim.material_override = plaster
			rim.transform = Transform3D(Basis(q), along * end)
			attach.add_child(rim)
		# Get-well-soon scribbles on the big casts.
		if bone.ends_with("UpLeg") or bone == "Spine1":
			for k in 3:
				var mark := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(r * 0.6, 0.012, 0.006)
				mark.mesh = bm
				mark.material_override = red if k == 1 else ink
				var spin := Basis(Vector3.UP, 0.4 + k * 0.5)
				var out := spin * Vector3(0, 0, r + 0.002)
				mark.transform = Transform3D(Basis(q) * spin * Basis(Vector3.FORWARD, randf_range(-0.4, 0.4)), along * (0.35 + k * 0.15) + Basis(q) * out)
				attach.add_child(mark)


## Quick procedural headwear for the stand-in racers.
func _build_accessory() -> Node3D:
	var root := Node3D.new()
	root.name = "Accessory"
	var mat := StandardMaterial3D.new()
	mat.albedo_color = accessory_color
	mat.roughness = 0.7
	match accessory:
		"cap":
			var dome := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.16
			sm.height = 0.18
			sm.is_hemisphere = true
			dome.mesh = sm
			dome.position = Vector3(0, 0.24, 0.0)
			root.add_child(dome)
			var brim := MeshInstance3D.new()
			var bm := CylinderMesh.new()
			bm.top_radius = 0.11
			bm.bottom_radius = 0.11
			bm.height = 0.016
			brim.mesh = bm
			brim.scale = Vector3(1.0, 1.0, 1.3)
			brim.position = Vector3(0, 0.245, 0.16)
			root.add_child(brim)
			# Grey bun poking out the back.
			var bun := MeshInstance3D.new()
			var hm := SphereMesh.new()
			hm.radius = 0.075
			hm.height = 0.15
			bun.mesh = hm
			var hair := StandardMaterial3D.new()
			hair.albedo_color = Color(0.82, 0.82, 0.86)
			bun.material_override = hair
			bun.position = Vector3(0, 0.2, -0.16)
			root.add_child(bun)
		"flatcap":
			var cap := MeshInstance3D.new()
			var fm := CylinderMesh.new()
			fm.top_radius = 0.15
			fm.bottom_radius = 0.17
			fm.height = 0.07
			cap.mesh = fm
			cap.scale = Vector3(1.0, 1.0, 1.15)
			cap.position = Vector3(0, 0.25, 0.02)
			cap.rotation = Vector3(0.12, 0, 0)
			root.add_child(cap)
			var peak := MeshInstance3D.new()
			var pkm := BoxMesh.new()
			pkm.size = Vector3(0.2, 0.015, 0.09)
			peak.mesh = pkm
			peak.position = Vector3(0, 0.235, 0.19)
			peak.rotation = Vector3(0.25, 0, 0)
			root.add_child(peak)
			# Big round specs.
			var glass := StandardMaterial3D.new()
			glass.albedo_color = Color(0.1, 0.1, 0.1)
			for gx in [-0.055, 0.055]:
				var lens := MeshInstance3D.new()
				var tm := TorusMesh.new()
				tm.inner_radius = 0.03
				tm.outer_radius = 0.038
				lens.mesh = tm
				lens.material_override = glass
				lens.position = Vector3(gx, 0.1, 0.16)
				lens.rotation = Vector3(PI * 0.5, 0, 0)
				root.add_child(lens)
		"bandage":
			var band := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.165
			cm.bottom_radius = 0.17
			cm.height = 0.08
			band.mesh = cm
			band.position = Vector3(0, 0.23, -0.01)
			root.add_child(band)
			var pad := MeshInstance3D.new()
			var pm := BoxMesh.new()
			pm.size = Vector3(0.05, 0.05, 0.02)
			pad.mesh = pm
			var red := StandardMaterial3D.new()
			red.albedo_color = Color(0.7, 0.05, 0.05)
			pad.material_override = red
			pad.position = Vector3(0.05, 0.23, 0.155)
			root.add_child(pad)
		"bun":
			var bun2 := MeshInstance3D.new()
			var b2 := SphereMesh.new()
			b2.radius = 0.06
			b2.height = 0.12
			bun2.mesh = b2
			bun2.position = Vector3(0, 0.17, -0.06)
			root.add_child(bun2)
	for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if m.material_override == null:
			m.material_override = mat
	return root


# --- Seated racers (wheelchair, stretcher) -------------------------------------

## Skeleton-space target poses for every body part while sitting or
## reclining. Built from the rest pose so it doesn't depend on the push clips.
func _seat_pose() -> Dictionary:
	if pose_mode == "stand":
		return _stand_pose()
	var out := {}
	var sk := ghost_skeleton
	var hips_rest := sk.get_bone_global_rest(bone_ids["Hips"])
	var pivot := hips_rest.origin
	var lean := seat_lean if pose_mode == "sit" else -recline_angle
	if pose_mode == "sit" and _nitro:
		lean = -0.2 # pinned back in the seat by the jet
	var urot := Basis(Vector3.BACK, -_steer * seat_roll) * Basis(Vector3.RIGHT, lean)
	var upper := Transform3D(urot, pivot - urot * pivot)
	out["Hips"] = upper * hips_rest
	out["Spine1"] = upper * sk.get_bone_global_rest(bone_ids["Spine1"])
	var head: Transform3D = upper * sk.get_bone_global_rest(bone_ids["Head"])
	if pose_mode == "recline":
		# Chin up: crane the neck forward to see where he's going.
		var hrot := Basis(Vector3.RIGHT, recline_angle * 0.75)
		head = Transform3D(hrot * head.basis, head.origin)
	out["Head"] = head
	# Arms: Gail's hands rest forward on the armrests, Gary props himself
	# up on his elbows.
	for side in ["Left", "Right"]:
		var sx := 1.0 if side == "Left" else -1.0
		var arm_id: int = bone_ids[side + "Arm"]
		var fore_id: int = bone_ids[side + "ForeArm"]
		var arm_rest := sk.get_bone_global_rest(arm_id)
		var fore_rest := sk.get_bone_global_rest(fore_id)
		var upper_len := arm_rest.origin.distance_to(fore_rest.origin)
		var d1: Vector3
		var d2: Vector3
		if pose_mode == "sit" and sit_hands == "handlebars":
			d1 = Vector3(0.15 * sx, -0.55, 0.85).normalized()
			d2 = Vector3(-0.2 * sx, 0.05, 1.0).normalized()
		elif pose_mode == "sit":
			d1 = Vector3(0.25 * sx, -0.85, 0.45).normalized()
			d2 = Vector3(0.05 * sx, -0.15, 1.0).normalized()
		else:
			d1 = Vector3(0.35 * sx, -1.0, -0.15).normalized()
			d2 = Vector3(0.1 * sx, 0.05, 1.0).normalized()
		var shoulder: Vector3 = upper * arm_rest.origin
		out[side + "Arm"] = Transform3D(_bone_along(arm_rest.basis, d1), shoulder)
		out[side + "ForeArm"] = Transform3D(_bone_along(fore_rest.basis, d2), shoulder + d1 * upper_len)
	# Legs off the un-tilted hips.
	var thigh := seat_thigh if pose_mode == "sit" else 1.5
	var knee := seat_knee if pose_mode == "sit" else 0.1
	var ankle := 0.0 if pose_mode == "sit" else -0.5
	var hips_leg := Transform3D(hips_rest.basis, hips_rest.origin)
	for side in ["Left", "Right"]:
		var up_id: int = _leg_ids[side + "UpLeg"]
		var leg_id: int = _leg_ids[side + "Leg"]
		var foot_id: int = _leg_ids[side + "Foot"]
		if up_id < 0 or leg_id < 0 or foot_id < 0:
			continue
		# A little nervous jiggle so they don't look stuffed.
		var jig := 0.06 * sin(Time.get_ticks_msec() * 0.006 + (0.0 if side == "Left" else 2.0))
		var knee_add := 0.0
		if pedal_legs and pose_mode == "sit":
			# Round and round: the knee comes up as the thigh does.
			var ph := pose_phase + (0.0 if side == "Left" else PI)
			jig = 0.38 * sin(ph)
			knee_add = 0.5 * sin(ph)
		var up := hips_leg * sk.get_bone_rest(up_id) * Transform3D(Basis(Vector3.RIGHT, (thigh + jig) * _leg_sign[side + "UpLeg"]), Vector3.ZERO)
		var leg := up * sk.get_bone_rest(leg_id) * Transform3D(Basis(Vector3.RIGHT, (knee + knee_add) * _leg_sign[side + "Leg"]), Vector3.ZERO)
		var foot := leg * sk.get_bone_rest(foot_id) * Transform3D(Basis(Vector3.RIGHT, ankle * _leg_sign[side + "Foot"]), Vector3.ZERO)
		out[side + "UpLeg"] = up
		out[side + "Leg"] = leg
		out[side + "Foot"] = foot
	return out


## Standing on a Segway: tall, hands on the bar, the whole body leaning
## into turns (steer) and forward with the throttle, pivoting at the feet.
func _stand_pose() -> Dictionary:
	var out := {}
	var sk := ghost_skeleton
	var hips_rest := sk.get_bone_global_rest(bone_ids["Hips"])
	var fwd_lean := clampf(0.06 + _accel * 0.05, -0.15, 0.3)
	if stand_style == "crutches":
		# Swing through on every vault: tip forward as the crutches plant.
		fwd_lean = 0.06 + 0.14 * maxf(sin(pose_phase), 0.0)
	elif stand_style == "elliptical":
		fwd_lean = 0.12
	if _nitro:
		fwd_lean = 0.35
	var r := Basis(Vector3.BACK, -_steer * stand_lean) * Basis(Vector3.RIGHT, fwd_lean)
	var foot_y := 0.0
	if _leg_ids.get("LeftFoot", -1) >= 0:
		foot_y = sk.get_bone_global_rest(_leg_ids["LeftFoot"]).origin.y
	var pivot := Vector3(0.0, foot_y, hips_rest.origin.z)
	var whole := Transform3D(r, pivot - r * pivot)
	for n in ["Hips", "Spine1", "Head"]:
		out[n] = whole * sk.get_bone_global_rest(bone_ids[n])
	for side in ["Left", "Right"]:
		var sx := 1.0 if side == "Left" else -1.0
		var arm_rest := sk.get_bone_global_rest(bone_ids[side + "Arm"])
		var fore_rest := sk.get_bone_global_rest(bone_ids[side + "ForeArm"])
		var upper_len := arm_rest.origin.distance_to(fore_rest.origin)
		var d1 := Vector3(0.12 * sx, -0.8, 0.55)
		var d2 := Vector3(-0.1 * sx, -0.25, 1.0)
		if stand_style == "crutches":
			# Hands on the crutch grips, just ahead of the hips.
			d1 = Vector3(0.3 * sx, -0.95, 0.12)
			d2 = Vector3(0.05 * sx, -0.5, 1.0)
		elif stand_style == "elliptical":
			# Pumping the handles, each arm against its leg.
			var swing := sin(pose_phase + (PI if side == "Left" else 0.0))
			d1 = Vector3(0.15 * sx, -0.75, 0.45 + 0.3 * swing)
			d2 = Vector3(-0.05 * sx, -0.05 + 0.2 * swing, 1.0)
		d1 = r * d1.normalized()
		d2 = r * d2.normalized()
		var shoulder: Vector3 = whole * arm_rest.origin
		out[side + "Arm"] = Transform3D(_bone_along(arm_rest.basis, d1), shoulder)
		out[side + "ForeArm"] = Transform3D(_bone_along(fore_rest.basis, d2), shoulder + d1 * upper_len)
	var hips_t: Transform3D = out["Hips"]
	for side in ["Left", "Right"]:
		var up_id: int = _leg_ids[side + "UpLeg"]
		var leg_id: int = _leg_ids[side + "Leg"]
		var foot_id: int = _leg_ids[side + "Foot"]
		if up_id < 0 or leg_id < 0 or foot_id < 0:
			continue
		# Knees soak up the bumps.
		var bob := 0.12 + 0.05 * sin(Time.get_ticks_msec() * 0.008 + (0.0 if side == "Left" else 1.5))
		var thigh_a := bob * 0.5
		var knee_a := bob
		var ankle_a := -bob * 0.5
		if stand_style == "crutches" and side == "Right":
			# The bad leg (in a cast) held up off the ground.
			thigh_a = 0.4
			knee_a = 0.95
			ankle_a = 0.2
		elif stand_style == "elliptical":
			var ph := pose_phase + (0.0 if side == "Left" else PI)
			thigh_a = 0.3 + 0.28 * sin(ph)
			knee_a = 0.35 + 0.35 * sin(ph)
			ankle_a = -0.15 - 0.15 * sin(ph)
		var up := hips_t * sk.get_bone_rest(up_id) * Transform3D(Basis(Vector3.RIGHT, thigh_a * _leg_sign[side + "UpLeg"]), Vector3.ZERO)
		var leg := up * sk.get_bone_rest(leg_id) * Transform3D(Basis(Vector3.RIGHT, knee_a * _leg_sign[side + "Leg"]), Vector3.ZERO)
		var foot := leg * sk.get_bone_rest(foot_id) * Transform3D(Basis(Vector3.RIGHT, ankle_a * _leg_sign[side + "Foot"]), Vector3.ZERO)
		out[side + "UpLeg"] = up
		out[side + "Leg"] = leg
		out[side + "Foot"] = foot
	return out


## rest_basis turned so its bone axis (+Y) points along dir.
func _bone_along(rest_basis: Basis, dir: Vector3) -> Basis:
	var from := rest_basis.y.normalized()
	var q := Quaternion(from, dir.normalized())
	return Basis(q) * rest_basis



# --- Power-ups ---------------------------------------------------------------------

func note_hit_by(attacker: FredDriver) -> void:
	if attacker and attacker != self:
		_last_hit_by = attacker
		_last_hit_time = Time.get_ticks_msec() / 1000.0


## The racer who hit us in the last couple of seconds, if any.
func blame() -> DerbyVehicle:
	if is_instance_valid(_last_hit_by) and Time.get_ticks_msec() / 1000.0 - _last_hit_time < 2.5:
		return _last_hit_by._vehicle as DerbyVehicle
	return null


func give_shield() -> void:
	shielded = true
	if _shield_fx == null:
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.85
		sm.height = 1.7
		mi.mesh = sm
		var mat := StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(0.35, 0.7, 1.0, 0.18)
		mat.rim_enabled = true
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = mat
		mi.top_level = true
		add_child(mi)
		_shield_fx = mi
	_shield_fx.visible = true


## Soak up a hit if Painkillers are active. Returns true if it was blocked.
func absorb_hit() -> bool:
	if _vehicle is DerbyVehicle and (_vehicle as DerbyVehicle).immune_time > 0.0 and (_vehicle as DerbyVehicle).rider == self:
		return true # respawn immunity
	if not shielded:
		return false
	shielded = false
	var at := get_focus_body().global_position
	Sfx.play("item_get", at, 2.0, 0.0)
	_spawn_pop(at)
	if _shield_fx:
		var fx := _shield_fx
		_shield_fx = null
		var tw := fx.create_tween()
		tw.tween_property(fx, "scale", Vector3.ONE * 1.6, 0.25)
		tw.tween_callback(fx.queue_free)
	return true


## Prune Juice: attack speed doubled for a while (POW icon overhead).
func give_power_hit(seconds := 12.0) -> void:
	prune_time = seconds
	if _power_fx == null:
		var spr := Sprite3D.new()
		spr.texture = load("res://assets/ui/items/power_hit.png")
		spr.pixel_size = 0.0022
		spr.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		spr.no_depth_test = true
		spr.top_level = true
		add_child(spr)
		_power_fx = spr


func give_chainsaw(seconds: float) -> void:
	chainsaw_time = seconds
	if _saw_fx == null:
		var attach := BoneAttachment3D.new()
		attach.bone_name = BONE_PREFIX + "RightHand"
		skeleton.add_child(attach)
		var root := Node3D.new()
		attach.add_child(root)
		var wood := StandardMaterial3D.new()
		wood.albedo_color = Color(0.45, 0.27, 0.12)
		var steel := StandardMaterial3D.new()
		steel.albedo_color = Color(0.8, 0.82, 0.86)
		steel.metallic = 1.0
		steel.roughness = 0.3
		var orange := StandardMaterial3D.new()
		orange.albedo_color = Color(0.95, 0.45, 0.1)
		# Shaft along the hand's +Y (down the fingers), blade at the end.
		var shaft := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.02
		cm.bottom_radius = 0.02
		cm.height = 0.8
		shaft.mesh = cm
		shaft.material_override = wood
		shaft.position = Vector3(0, 0.4, 0)
		root.add_child(shaft)
		var motor := MeshInstance3D.new()
		var mm := BoxMesh.new()
		mm.size = Vector3(0.1, 0.12, 0.14)
		motor.mesh = mm
		motor.material_override = orange
		motor.position = Vector3(0, 0.7, 0)
		root.add_child(motor)
		var blade := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.02, 0.32, 0.1)
		blade.mesh = bm
		blade.material_override = steel
		blade.position = Vector3(0, 0.92, 0.02)
		root.add_child(blade)
		_saw_fx = attach
		_saw_snd = Sfx.make_loop("saw_loop", root, -10.0, 4.0)
	_saw_fx.visible = true
	if _saw_snd and not _saw_snd.playing:
		_saw_snd.play()


## Gary's IV pole is in hand (and not swapped for a chainsaw cane).
func _lance_ready() -> bool:
	return iv_lance and chainsaw_time <= 0.0 and not _loose.has("RightForeArm") and not _loose.has("RightArm")


func _lancing() -> bool:
	return _strike == "punch" and _strike_side == "Right" and _lance_ready()


func _build_iv_lance() -> void:
	# Not glued to the hand bone (the floppy ragdoll wrist would wave it
	# about): it follows the fist but is aimed by _update_lance(), couched
	# under the arm and pointing down the road like a proper jousting lance.
	var root := Node3D.new()
	root.name = "IVLance"
	root.top_level = true
	add_child(root)
	_lance_hand = skeleton.find_bone(BONE_PREFIX + "RightHand")
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.78, 0.8, 0.84)
	steel.metallic = 1.0
	steel.roughness = 0.25
	var bag_mat := StandardMaterial3D.new()
	bag_mat.albedo_color = Color(0.85, 0.95, 1.0, 0.55)
	bag_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bag_mat.roughness = 0.1
	var fluid := StandardMaterial3D.new()
	fluid.albedo_color = Color(0.95, 0.85, 0.2)
	var black := StandardMaterial3D.new()
	black.albedo_color = Color(0.08, 0.08, 0.08)
	# Pole along the hand's +Y (down the fingers), pointing out like a lance.
	var length := lance_reach + 0.25
	var pole := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.016
	cm.bottom_radius = 0.016
	cm.height = length + LANCE_BUTT
	pole.mesh = cm
	pole.material_override = steel
	pole.position = Vector3(0, (length - LANCE_BUTT) * 0.5, 0)
	root.add_child(pole)
	# The wheeled base sits just in front of the fist like a jousting
	# lance's hand guard; the butt end tucks back under his armpit.
	var base := Node3D.new()
	base.position = Vector3(0, 0.12, 0)
	root.add_child(base)
	for k in 5:
		var a := k * TAU / 5.0
		var leg := MeshInstance3D.new()
		var lm := BoxMesh.new()
		lm.size = Vector3(0.018, 0.018, 0.15)
		leg.mesh = lm
		leg.material_override = steel
		leg.rotation = Vector3(0, a, 0)
		leg.position = Vector3(sin(a), 0, cos(a)) * 0.075
		base.add_child(leg)
		var wheel := MeshInstance3D.new()
		var wm := SphereMesh.new()
		wm.radius = 0.02
		wm.height = 0.04
		wheel.mesh = wm
		wheel.material_override = black
		wheel.position = Vector3(sin(a), 0, cos(a)) * 0.15
		base.add_child(wheel)
	# Hook crossbar and a sloshing bag at the business end.
	var bar := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.24, 0.02, 0.02)
	bar.mesh = bm
	bar.material_override = steel
	bar.position = Vector3(0, length - 0.05, 0)
	root.add_child(bar)
	var bag := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(0.1, 0.16, 0.05)
	bag.mesh = sm
	bag.material_override = bag_mat
	bag.position = Vector3(0.1, length - 0.16, 0)
	root.add_child(bag)
	var juice := MeshInstance3D.new()
	var jm := BoxMesh.new()
	jm.size = Vector3(0.085, 0.09, 0.04)
	juice.mesh = jm
	juice.material_override = fluid
	juice.position = Vector3(0.1, length - 0.2, 0)
	root.add_child(juice)
	# Pointy rubber stopper on the tip.
	var tip := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 0.0
	tm.bottom_radius = 0.035
	tm.height = 0.1
	tip.mesh = tm
	tip.material_override = black
	tip.position = Vector3(0, length + 0.05, 0)
	root.add_child(tip)
	_lance_fx = root
	_lance_dir = Vector3.ZERO


## Keep the IV pole in Gary's fist, couched and level when he's cruising,
## swung onto the target when he charges.
func _update_lance(delta: float) -> void:
	if _lance_fx == null or not _lance_fx.visible:
		return
	if _loose.has("RightForeArm") or _loose.has("RightArm") or _lance_hand < 0:
		_lance_fx.visible = false
		return
	var hand_xf := skeleton.global_transform * skeleton.get_bone_global_pose(_lance_hand)
	if not _seated or _vehicle == null:
		# Thrown clear: it tumbles along with his fist.
		_lance_fx.global_transform = hand_xf.orthonormalized()
		_lance_dir = Vector3.ZERO
		return
	var hand := hand_xf.origin
	var fwd := global_basis.z
	if _vehicle:
		fwd = _vehicle.global_basis.z
	# Resting: level, angled a touch out past the stretcher's corner.
	var side := (_vehicle.global_basis.x if _vehicle else global_basis.x) * -0.12
	var want := (fwd + side + Vector3.UP * 0.04).normalized()
	if _lancing() and _strike_t >= STRIKE_WINDUP:
		want = _strike_dir.normalized()
	elif _lancing():
		# Wind-up: draw it back and up a little before the thrust.
		want = (fwd + Vector3.UP * 0.25 + side).normalized()
	if _lance_dir == Vector3.ZERO:
		_lance_dir = want
	_lance_dir = _lance_dir.slerp(want, 1.0 - exp(-18.0 * delta)).normalized()
	# Pole runs along +Y of the lance node.
	var y := _lance_dir
	var x := y.cross(Vector3.UP)
	if x.length_squared() < 0.0001:
		x = global_basis.x
	x = x.normalized()
	var z := x.cross(y).normalized()
	_lance_fx.global_transform = Transform3D(Basis(x, y, z), hand)


## Put prosthetics where limbs are missing. Returns false if nothing was missing.
func fit_prosthetics() -> bool:
	if _severed.is_empty() or not _seated:
		return false
	var fitted: Array[String] = []
	for limb in _severed:
		fitted.append(limb)
		for c in LIMB_CHILDREN.get(limb, []):
			if not fitted.has(c):
				fitted.append(c)
	var vel := Vector3.ZERO
	if _vehicle is RigidBody3D:
		vel = (_vehicle as RigidBody3D).linear_velocity
	# Snap the body back into its pose with the new parts on.
	if simulator.is_simulating_physics():
		simulator.physical_bones_stop_simulation()
	for i in skeleton.get_bone_count():
		skeleton.set_bone_pose(i, ghost_skeleton.get_bone_pose(i))
	var sxf := skeleton.global_transform
	for n in bones:
		var b: PhysicalBone3D = bones[n]
		b.global_transform = sxf * skeleton.get_bone_global_pose(bone_ids[n]) * b.body_offset
	_reattach_limbs()
	for b: PhysicalBone3D in bones.values():
		b.add_collision_exception_with(_vehicle)
	simulator.physical_bones_start_simulation()
	for b: PhysicalBone3D in bones.values():
		b.linear_velocity = vel
		b.angular_velocity = Vector3.ZERO
		b.reset_physics_interpolation()
	# Chrome sleeves on the new parts.
	var chrome := StandardMaterial3D.new()
	chrome.albedo_color = Color(0.82, 0.85, 0.9)
	chrome.metallic = 1.0
	chrome.roughness = 0.25
	for limb in fitted:
		var attach := BoneAttachment3D.new()
		attach.bone_name = BONE_PREFIX + limb
		skeleton.add_child(attach)
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		var r: float = RAGDOLL[limb][1] + 0.012
		cm.top_radius = r
		cm.bottom_radius = r * 0.85
		cm.height = 0.22
		mi.mesh = cm
		mi.material_override = chrome
		mi.position = Vector3(0, 0.12, 0)
		attach.add_child(mi)
		_prosthetic_fx.append(attach)
	_spawn_pop(get_focus_body().global_position)
	return true


func _update_items(delta: float) -> void:
	var head: Node3D = bones.get("Head")
	if _shield_fx and head:
		_shield_fx.global_position = bones["Spine1"].global_position
	if prune_time > 0.0:
		prune_time -= delta
		if prune_time <= 0.0 and _power_fx:
			_power_fx.queue_free()
			_power_fx = null
	if _power_fx and head:
		var t := Time.get_ticks_msec() / 1000.0
		_power_fx.global_position = head.global_position + Vector3.UP * (0.75 + 0.05 * sin(t * 6.0))
		_power_fx.scale = Vector3.ONE * (1.0 + 0.12 * sin(t * 10.0))
	if _lance_fx:
		_lance_fx.visible = chainsaw_time <= 0.0
	if chainsaw_time > 0.0:
		chainsaw_time -= delta
		if chainsaw_time <= 0.0 and _saw_fx:
			_saw_fx.visible = false
			if _saw_snd:
				_saw_snd.stop()
