class_name Checkpoint
extends Area3D
## A gate the vehicle must drive through in order. Index 0 is the start/finish
## line. The gate's own transform (forward = +Z) is used as the respawn point.

signal vehicle_entered(checkpoint: Checkpoint, vehicle: DerbyVehicle)

@export var index := 0
@export var respawn_height := 0.6


func _ready() -> void:
	collision_layer = GameManager.LAYER_TRIGGERS
	collision_mask = GameManager.LAYER_VEHICLES
	monitorable = false
	body_entered.connect(_on_body_entered)


func get_respawn_transform() -> Transform3D:
	var xform := global_transform
	xform.origin += Vector3.UP * respawn_height
	return xform


func _on_body_entered(body: Node3D) -> void:
	if body is DerbyVehicle:
		vehicle_entered.emit(self, body)
