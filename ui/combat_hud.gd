extends CanvasLayer

var health: ProgressBar
var stamina: ProgressBar
var status: Label
var panel: PanelContainer
var special: Label
var objective: Label
var scoreboard: Label
var environment: Label
var interaction: Label
const Flow = preload("res://systems/match_flow.gd")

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
	objective = Label.new()
	column.add_child(objective)
	interaction = Label.new()
	column.add_child(interaction)
	environment = Label.new()
	environment.add_theme_color_override("font_color", Color("#ffd166"))
	column.add_child(environment)
	scoreboard = Label.new()
	column.add_child(scoreboard)
	panel.hide()

func update_values(combat: SteelCombat, view: Dictionary, active: bool, show_scores: bool, carried: String, hazard_notice: String, lever_near: bool) -> void:
	panel.visible = active
	health.max_value = combat.rules.max_health
	stamina.max_value = combat.rules.max_stamina
	health.value = combat.health
	stamina.value = combat.stamina
	var last_man: bool = view.mode == Flow.Mode.LAST_MAN_STANDING
	if combat.health > 0:
		status.text = combat.weapon.display_name
	else:
		status.text = "Eliminado nesta rodada" if last_man else "Aguardando respawn"
	var seconds: int = view.remaining
	var goal := "Rodada %d/%d · Sobreviva" % [view.round_number, view.rounds] if last_man \
		else "Primeiro a %d eliminações" % view.score_limit
	objective.text = "%02d:%02d · %s" % [int(seconds / 60.0), seconds % 60, goal]
	scoreboard.visible = show_scores
	if show_scores:
		var lines := PackedStringArray()
		for id: int in view.players:
			lines.append("%s · %d" % [view.players[id].nickname, view.scores.get(id, 0)])
		scoreboard.text = "\n".join(lines)
	interaction.visible = combat.health > 0
	if carried.is_empty():
		interaction.text = "E · Acionar alavanca" if lever_near else "E · Pegar objeto"
	else:
		interaction.text = carried + " · R arremessa · G solta"
	environment.text = hazard_notice
	environment.visible = not hazard_notice.is_empty()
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
