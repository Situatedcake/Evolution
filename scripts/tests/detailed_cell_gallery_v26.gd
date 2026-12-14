extends Node2D

const CELL := preload("res://scenes/organisms/visualas/amoeba_visual.tscn")
const IDS := ["pseudopodia", "flagella", "cilia", "protective_shell", "photoreceptor", "chloroplasts"]

func _ready() -> void:
	for i in range(8):
		var source := OrganismGenome.new()
		for id in IDS:
			source.set_structure_level(id, 0)
		if i < 6:
			source.set_structure_level(IDS[i], 5)
		elif i == 6:
			for id in IDS:
				source.set_structure_level(id, 5)
		var cell = CELL.instantiate()
		add_child(cell)
		cell.position = Vector2(160 + (i % 4) * 260, 145 + floori(float(i) / 4.0) * 270)
		cell.scale = Vector2.ONE * 1.05
		cell.detailed_membrane = true
		cell.detailed_cytoplasm = true
		cell.detailed_structures = true
		var organs = cell.get_node("Organelles")
		organs.detailed_nucleus = true
		organs.detailed_mitochondria = true
		organs.detailed_vacuoles = true
		organs.detailed_structures = true
		cell.set_visual_genome(source)
		organs.set_organelle_counts(5, 3)
		assert(cell.pseudopodia_enabled == (source.get_structure_level("pseudopodia") > 0))
		assert(cell.flagella_level == source.get_structure_level("flagella"))
		assert(cell.cilia_level == source.get_structure_level("cilia"))
		assert(cell.protective_shell_level == source.get_structure_level("protective_shell"))
		assert(organs.chloroplast_level == source.get_structure_level("chloroplasts"))
		assert(organs.photoreceptor_level == source.get_structure_level("photoreceptor"))
		var label := Label.new()
		label.text = IDS[i] if i < 6 else ("All structures" if i == 6 else "No structures")
		label.position = cell.position + Vector2(-85, 100)
		label.add_theme_font_size_override("font_size", 19)
		add_child(label)
	print("Detailed cell gallery: structural level mapping checks passed")
