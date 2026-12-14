class_name DerbyDriver
extends Node3D
## Base class for anyone driving a DerbyVehicle. The vehicle only talks to
## its driver through these functions, so a new character just has to
## extend this and fill them in.

@warning_ignore("unused_signal")
signal ejected
@warning_ignore("unused_signal")
signal seated
## A body part came off (bone name like "LeftArm").
@warning_ignore("unused_signal")
signal limb_lost(limb: String)

## This racer's booster sound: a looping file in assets/sfx ("" = the
## vehicle's default), its pitch and its volume.
@export var boost_sound := ""
@export var boost_pitch := 1.0
@export var boost_volume_db := -6.0


## Attach to the vehicle at the given anchor and go back to animated mode.
func seat_on(_vehicle: PhysicsBody3D, _anchor: Node3D) -> void:
	pass


## Go limp. Velocities are the vehicle's motion just before the impact.
func eject(_inherited_velocity: Vector3, _inherited_angular: Vector3, _pivot: Vector3) -> void:
	pass


func is_seated() -> bool:
	return true


## Node the camera should follow while the driver is a ragdoll.
func get_focus_body() -> Node3D:
	return self


## Called every physics tick by the vehicle so the driver can animate.
## speed: forward m/s, steer: -1 (right) .. 1 (left), riding: standing on the cart.
func update_drive_state(_speed: float, _steer: float, _riding: bool) -> void:
	pass


func celebrate() -> void:
	pass


## A hit landed: wobble for a moment (0..1).
func stagger(_amount: float) -> void:
	pass


func set_nitro(_on: bool) -> void:
	pass


## 0..1: how well the driver can still push (1 = all limbs attached).
func get_mobility() -> float:
	return 1.0


## The cart took a hit; pass some of it on to a random arm or leg.
func hurt_limbs(_amount: float) -> void:
	pass


## Body part to point the camera at when a limb comes off.
func get_limb_node(_limb: String) -> Node3D:
	return null
