class_name PlanetFrameMetrics
extends Resource

## World-space board frame geometry metrics used for 3D camera framing and Koro rim placement.
@export var outer_half_x: float = 4.28
@export var top_outer_z: float = -4.25
@export var top_rim_z: float = -3.66
@export var top_inner_z: float = -3.11
@export var bottom_outer_z: float = 4.26


func to_dict() -> Dictionary:
	return {
		"outer_half_x": outer_half_x,
		"top_outer_z": top_outer_z,
		"top_rim_z": top_rim_z,
		"top_inner_z": top_inner_z,
		"bottom_outer_z": bottom_outer_z,
	}
