extends Control
class_name OrganismPreview

var organism: Organism
var appearance: OrganismVisual

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func show_organism(cell: Organism) -> void:
	if organism != cell:
		organism = cell
		appearance = OrganismVisual.new(cell) if cell != null else null
	queue_redraw()


func _draw() -> void:
	if organism == null or appearance == null or not organism.state.alive:
		return
	var diameter := maxf(organism.stats.body_radius * 2.0, 1.0)
	var aspect := maxf(1.0, organism.genome.body_aspect_ratio)
	var flagella := organism.genome.get_structure_level("flagella")
	var reach := 1.52 if flagella == 0 else 1.43 + float(flagella) * 0.22
	var scale_factor := minf(size.x, size.y) * 0.88 / (diameter * reach * aspect)
	var center := size * 0.5
	if flagella > 0:
		center += organism.state.direction.normalized() * diameter * scale_factor * 0.16
	appearance.draw_at(self, organism, false, center, scale_factor, 1.0, 3)
