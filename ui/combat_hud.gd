extends CanvasLayer

var health: ProgressBar
var stamina: ProgressBar
var status: Label
var panel: PanelContainer
var special: Label

func _ready() -> void:
	panel = PanelContainer.new()
	panel.position = Vector2(24, 24)
	add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	panel.add_child(margin)
	var column := VBoxContainer.new()
	margin.add_child(column)
	health = _meter(column, "Vida", Color("#c74d42"))
	stamina = _meter(column, "Stamina", Color("#c7a94a"))
	status = Label.new()
	column.add_child(status)
	special = Label.new()
	column.add_child(special)
	panel.hide()

func update_values(combat: SteelCombat, active: bool) -> void:
	panel.visible = active
	health.max_value = combat.rules.max_health
	stamina.max_value = combat.rules.max_stamina
	health.value = combat.health
	stamina.value = combat.stamina
	status.text = combat.weapon.display_name if combat.health > 0 else "Aguardando respawn"
	special.visible = combat.health > 0
	var cooldown := " (%.1f s)" % combat.special_wait if combat.special_wait > 0.0 else ""
	special.text = "Q · " + combat.weapon.special_name + cooldown

func _meter(column: VBoxContainer, label_text: String, color: Color) -> ProgressBar:
	var label := Label.new()
	label.text = label_text
	column.add_child(label)
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(176, 14)
	bar.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	bar.add_theme_stylebox_override("fill", fill)
	column.add_child(bar)
	return bar
