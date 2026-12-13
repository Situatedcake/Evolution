class_name LifeHistory
extends RefCounted

var lifetime := 0.0
var moving_time := 0.0
var distance := 0.0
var starvation_time := 0.0
var cold_time := 0.0
var cold_dose := 0.0
var heat_time := 0.0
var heat_dose := 0.0
var chemical_time := 0.0
var chemical_dose := 0.0
var light_exposure := 0.0
var damage_received := 0.0
var food_energy := 0.0
var food_mass_by_type: Dictionary[StringName, float] = {}
var food_energy_by_type: Dictionary[StringName, float] = {}
var predation_energy := 0.0
var predation_damage := 0.0
var prey_kills := 0
var prey_energy_consumed := 0.0
var prey_biomass_consumed := 0.0
var hunt_time := 0.0
var hunt_search_time := 0.0
var hunt_pursuit_time := 0.0
var hunt_contact_time := 0.0
var attack_energy_spent := 0.0
var basal_energy_spent := 0.0
var movement_energy_spent := 0.0
var detritus_mass_ingested := 0.0
var photosynthesis_energy := 0.0
var reproductions := 0
var use_time: Dictionary[String, float] = {}
var use_count: Dictionary[String, int] = {}
var _in_use: Dictionary[String, bool] = {}


func record_food(id: StringName, consumed_mass: float, assimilated_energy: float) -> void:
	if consumed_mass <= 0.0 or not is_finite(consumed_mass):
		return
	var safe_energy := maxf(0.0, assimilated_energy) if is_finite(assimilated_energy) else 0.0
	food_mass_by_type[id] = food_mass_by_type.get(id, 0.0) + consumed_mass
	food_energy_by_type[id] = food_energy_by_type.get(id, 0.0) + safe_energy
	food_energy += safe_energy


func record_step(delta: float, travelled: float, starving: bool, cold: float, heat: float,
		chemical: float, light: float, usage: Dictionary[String, float]) -> void:
	lifetime += delta
	distance += travelled
	if travelled > 0.0:
		moving_time += delta
	if starving:
		starvation_time += delta
	if cold > 0.0:
		cold_time += delta
		cold_dose += cold * delta
	if heat > 0.0:
		heat_time += delta
		heat_dose += heat * delta
	if chemical > 0.0:
		chemical_time += delta
		chemical_dose += chemical * delta
	light_exposure += light * delta
	for id in StructureCatalog.IDS:
		var active: bool = usage.get(id, 0.0) > 0.0
		if active:
			use_time[id] = use_time.get(id, 0.0) + delta
			if not _in_use.get(id, false):
				use_count[id] = use_count.get(id, 0) + 1
		_in_use[id] = active
