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

func update_values(combat: SteelCombat, view: Dictionary, local_id: int, active: bool, combo: int, show_scores: bool, carried: String, hazard_notice: String, lever_near: bool) -> void:
	panel.visible = active
	health.max_value = combat.rules.max_health
	stamina.max_value = combat.rules.max_stamina
	health.value = combat.health
	stamina.value = combat.stamina
	var rounds_mode := Flow.round_mode(view.mode)
	if combat.state == SteelCombat.State.CHARGING:
		status.text = "Golpe carregado pronto" if combat.charge_time >= combat.rules.charge_threshold else "Preparando golpe"
	elif combo > 1 and combat.health > 0 and carried.is_empty():
		status.text = "Clique esquerdo · Combo %d/%d" % [combo, combat.weapon.combo_followups.size() + 1]
	elif combat.health > 0:
		status.text = combat.weapon.display_name
	else:
		status.text = "Eliminado nesta rodada" if rounds_mode else "Aguardando respawn"
	var seconds: int = view.remaining
	objective.text = "%02d:%02d · %s" % [int(seconds / 60.0), seconds % 60, _objective_text(view, local_id)]
	if Flow.team_mode(view.mode):
		var team: int = view.teams.get(local_id, -1)
		if team >= 0:
			status.text += " · Equipe " + Flow.TEAM_NAMES[team]
		objective.text += "\nAzul %d × %d Vermelho · Meta %d" % [view.team_scores[0], view.team_scores[1], view.score_limit]
	elif view.mode == Flow.Mode.KING_OF_THE_HILL:
		objective.text += "\nPontos: %d/%d" % [view.scores.get(local_id, 0), view.score_limit]
	scoreboard.visible = show_scores
	if show_scores:
		var lines := PackedStringArray()
		for id: int in view.players:
			var team: int = view.teams.get(id, -1)
			var side: String = " · " + Flow.TEAM_NAMES[team] if team >= 0 else ""
			lines.append("%s%s · %d" % [view.players[id].nickname, side, view.scores.get(id, 0)])
		scoreboard.text = "\n".join(lines)
	interaction.visible = combat.health > 0
	if carried.is_empty():
		interaction.text = "E · Acionar alavanca" if lever_near else "E · Pegar objeto"
	else:
		interaction.text = carried + " · Esq. arremessa · Dir. solta"
	environment.text = hazard_notice
	environment.visible = not hazard_notice.is_empty()
	special.visible = combat.health > 0 and combat.weapon.special != null and carried.is_empty()
	if special.visible:
		var cooldown := " (%.1f s)" % combat.special_wait if combat.special_wait > 0.0 else ""
		special.text = "Q · " + combat.weapon.special_name + cooldown

func _objective_text(view: Dictionary, local_id: int) -> String:
	match int(view.mode):
		Flow.Mode.LAST_MAN_STANDING, Flow.Mode.DUEL:
			return "Rodada %d/%d · Sobreviva" % [view.round_number, view.rounds]
		Flow.Mode.KING_OF_THE_HILL:
			match int(view.objectives.controller):
				-1: return "Área contestada"
				0: return "Controle a área marcada"
			if view.objectives.controller == local_id:
				return "Você controla a área"
			return "Área controlada por " + view.players.get(view.objectives.controller, {}).get("nickname", "adversário")
		Flow.Mode.CAPTURE_THE_FLAG:
			var team: int = view.teams.get(local_id, -1)
			if team >= 0 and view.objectives.carriers[1 - team] == local_id:
				if view.objectives.carriers[team] != 0 or view.objectives.returns[team] > 0.0:
					return "Recupere sua bandeira para pontuar"
				return "Leve a bandeira à sua base"
			if team >= 0 and (view.objectives.carriers[team] != 0 or view.objectives.returns[team] > 0.0):
				return "Sua bandeira saiu da base"
			return "Capture a bandeira inimiga"
		Flow.Mode.TAVERN_BRAWL:
			return "Brigue com punhos e objetos"
	return "Primeiro a %d eliminações" % view.score_limit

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
