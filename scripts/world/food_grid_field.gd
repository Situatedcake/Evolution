class_name FoodGridField
extends RefCounted

var amounts := PackedFloat32Array()
var capacities := PackedFloat32Array()


func _init(size: int = WorldGrid.COUNT) -> void:
	amounts.resize(size)
	capacities.resize(size)
