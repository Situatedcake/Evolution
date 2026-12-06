class_name OrganismMemory
extends RefCounted

var food: Dictionary = {}
var danger: Dictionary = {}
var visited: Dictionary = {}

func remember(table: Dictionary, key: Variant, observation: Dictionary, now: float, limit: int) -> void:
	table.erase(key)
	if table.size() >= limit:
		table.erase(table.keys()[0])
	observation.time = now
	table[key] = observation

func confidence(record: Dictionary, now: float) -> float:
	return clampf(1.0 - (now - float(record.time)) / 35.0, 0.0, 1.0)

func expire(now: float) -> void:
	for table: Dictionary in [food, danger, visited]:
		for key in table.keys():
			if confidence(table[key], now) <= 0.0:
				table.erase(key)
