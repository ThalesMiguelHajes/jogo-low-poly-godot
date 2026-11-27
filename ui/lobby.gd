extends CanvasLayer

signal ready_changed(is_ready: bool, nickname: String, weapon_id: StringName, color_index: int)
signal configure_requested(mode: int, duration: int, score_limit: int, rounds: int, max_players: int, chaos_level: int, hazards_enabled: bool, arena_id: StringName)
signal advance_requested
signal leave_requested

const Arenas = preload("res://resources/arenas/catalog.gd")
const Catalog = preload("res://resources/weapons/catalog.gd")
const CHAOS_NAMES := ["Low", "Normal", "High", "Absolute Chaos"]
const COLOR_NAMES := ["Azul", "Vermelho", "Amarelo", "Verde", "Roxo", "Rosa", "Turquesa", "Laranja"]
const Flow = preload("res://systems/match_flow.gd")

var panel: PanelContainer
var content: VBoxContainer
var heading: Label
var info: Label
var roster: Label
var host_endpoint: Label
var nickname: LineEdit
var ready_box: CheckButton
var loadout: GridContainer
var weapon_choice: OptionButton
var color_choice: OptionButton
var mode: OptionButton
var duration: SpinBox
var score_limit: SpinBox
var rounds: SpinBox
var max_players: SpinBox
var chaos: OptionButton
var hazards: CheckButton
var map_choice: OptionButton
var settings: GridContainer
var advance_button: Button

func _ready() -> void:
	panel = PanelContainer.new()
	panel.position = Vector2(24, 24)
	add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	panel.add_child(margin)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.x = 335.0
	margin.add_child(scroll)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 315.0
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(column)
	content = column
	content.minimum_size_changed.connect(_resize_panel)
	get_viewport().size_changed.connect(_resize_panel)
	heading = Label.new()
	heading.add_theme_font_size_override("font_size", 24)
	column.add_child(heading)
	info = Label.new()
	column.add_child(info)
	host_endpoint = Label.new()
	host_endpoint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	host_endpoint.hide()
	column.add_child(host_endpoint)
	roster = Label.new()
	column.add_child(roster)
	nickname = LineEdit.new()
	nickname.placeholder_text = "Apelido"
	nickname.max_length = 20
	nickname.text_submitted.connect(func(_value: String) -> void: _send_profile())
	nickname.focus_exited.connect(_send_profile)
	column.add_child(nickname)
	loadout = GridContainer.new()
	loadout.columns = 2
	column.add_child(loadout)
	var weapon_label := Label.new()
	weapon_label.text = "Arma"
	loadout.add_child(weapon_label)
	weapon_choice = OptionButton.new()
	for weapon in Catalog.ALL:
		weapon_choice.add_item(weapon.display_name)
	loadout.add_child(weapon_choice)
	var color_label := Label.new()
	color_label.text = "Cor"
	loadout.add_child(color_label)
	color_choice = OptionButton.new()
	for color in COLOR_NAMES:
		color_choice.add_item(color)
	loadout.add_child(color_choice)
	weapon_choice.item_selected.connect(func(_index: int) -> void: _send_profile())
	color_choice.item_selected.connect(func(_index: int) -> void: _send_profile())
	ready_box = CheckButton.new()
	ready_box.text = "Pronto"
	ready_box.toggled.connect(func(_value: bool) -> void: _send_profile())
	column.add_child(ready_box)
	settings = GridContainer.new()
	settings.columns = 2
	column.add_child(settings)
	_setting_label("Arena")
	map_choice = OptionButton.new()
	for arena in Arenas.ALL:
		map_choice.add_item(arena.display_name)
		map_choice.get_popup().set_item_tooltip(map_choice.item_count - 1, arena.description)
	map_choice.item_selected.connect(func(_index: int) -> void: _send_settings())
	settings.add_child(map_choice)
	_setting_label("Modo")
	mode = OptionButton.new()
	mode.add_item("Free for All")
	mode.add_item("Last Man Standing")
	mode.item_selected.connect(func(_index: int) -> void: _send_settings())
	settings.add_child(mode)
	duration = _number("Duração (min)", 1, 15)
	score_limit = _number("Limite de pontos", 1, 50)
	rounds = _number("Rodadas", 1, 9)
	max_players = _number("Vagas", 2, 8)
	_setting_label("Chaos Level")
	chaos = OptionButton.new()
	for label in CHAOS_NAMES:
		chaos.add_item(label)
	chaos.item_selected.connect(func(_index: int) -> void: _send_settings())
	settings.add_child(chaos)
	_setting_label("Eventos")
	hazards = CheckButton.new()
	hazards.toggled.connect(func(_active: bool) -> void: _send_settings())
	settings.add_child(hazards)
	advance_button = Button.new()
	advance_button.pressed.connect(func() -> void: advance_requested.emit())
	column.add_child(advance_button)
	var leave := Button.new()
	leave.text = "Sair da sessão"
	leave.pressed.connect(func() -> void: leave_requested.emit())
	column.add_child(leave)
	panel.hide()
	_resize_panel()

func _resize_panel() -> void:
	var available := maxf(64.0, get_viewport().get_visible_rect().size.y - 48.0)
	panel.size.y = minf(available, content.get_combined_minimum_size().y + 32.0)

func show_host_endpoint(port: int) -> void:
	var addresses := PackedStringArray()
	for address in IP.get_local_addresses():
		if address.is_valid_ip_address() and not address.contains(":") \
				and not address.begins_with("127.") and not address.begins_with("169.254.") \
				and address != "0.0.0.0":
			addresses.append(address)
	var hosts := ", ".join(addresses) if not addresses.is_empty() else "Nenhum IPv4 de rede encontrado"
	host_endpoint.text = "IP do host: %s\nPorta UDP: %d" % [hosts, port]

func render(view: Dictionary, local_id: int) -> void:
	var phase: int = view.phase
	var in_lobby := phase == Flow.Phase.LOBBY
	var host := local_id == 1
	host_endpoint.visible = in_lobby and host
	var last_man := int(view.mode) == Flow.Mode.LAST_MAN_STANDING
	var mode_name := "Last Man Standing" if last_man else "Free for All"
	var lines := PackedStringArray()
	var can_start: bool = view.players.size() >= 2
	for id: int in view.players:
		var entry: Dictionary = view.players[id]
		var suffix := "Pronto" if entry.ready else "Aguardando"
		if not in_lobby:
			suffix = str(view.scores.get(id, 0))
		lines.append("%s · %s · %s" % [entry.nickname, entry.weapon, suffix])
		can_start = can_start and entry.ready
	roster.text = "\n".join(lines)
	var titles := ["Lobby", "Partida", "Fim de rodada", "Resultado final"]
	heading.text = titles[phase]
	var arena := Arenas.find(view.arena_id)
	info.text = "%s · %s · %d min" % [arena.display_name, mode_name, int(float(view.duration) / 60.0)]
	map_choice.select(Arenas.ALL.find(arena))
	for index in range(Arenas.ALL.size()):
		map_choice.set_item_disabled(index, int(view.mode) not in Arenas.ALL[index].compatible_modes)
	info.text += " · %d/%d" % [view.players.size(), view.max_players]
	if in_lobby:
		info.text += "\n%d rodadas" % view.rounds if last_man else "\n%d pontos para vencer" % view.score_limit
		var event_setting := "eventos ativos" if view.hazards_enabled else "eventos desligados"
		info.text += "\n%s · %s" % [CHAOS_NAMES[view.chaos_level], event_setting]
	else:
		var winner_names := PackedStringArray()
		for id: int in view.winners:
			if view.players.has(id):
				winner_names.append(view.players[id].nickname)
		if winner_names.size() == 1:
			info.text += "\nVencedor: " + winner_names[0]
		else:
			info.text += "\nEmpate" + (": " + ", ".join(winner_names) if not winner_names.is_empty() else "")
	nickname.visible = in_lobby
	loadout.visible = in_lobby
	ready_box.visible = in_lobby
	if view.players.has(local_id):
		var me: Dictionary = view.players[local_id]
		if not nickname.has_focus():
			nickname.text = me.nickname
		ready_box.set_pressed_no_signal(me.ready)
		weapon_choice.select(Catalog.ALL.find(Catalog.find(me.weapon_id)))
		color_choice.select(me.color)
	settings.visible = in_lobby and host
	mode.select(view.mode)
	duration.set_value_no_signal(int(float(view.duration) / 60.0))
	score_limit.set_value_no_signal(view.score_limit)
	rounds.set_value_no_signal(view.rounds)
	max_players.set_value_no_signal(view.max_players)
	chaos.select(view.chaos_level)
	hazards.set_pressed_no_signal(view.hazards_enabled)
	score_limit.editable = not last_man
	rounds.editable = last_man
	advance_button.visible = host
	var actions := ["Iniciar partida", "", "Próxima rodada", "Voltar ao lobby"]
	advance_button.text = actions[phase]
	advance_button.disabled = in_lobby and not can_start
	panel.visible = phase != Flow.Phase.PLAYING

func _number(label_text: String, minimum: int, maximum: int) -> SpinBox:
	_setting_label(label_text)
	var value := SpinBox.new()
	value.min_value = minimum
	value.max_value = maximum
	value.value_changed.connect(func(_value: float) -> void: _send_settings())
	settings.add_child(value)
	return value

func _setting_label(label_text: String) -> void:
	var label := Label.new()
	label.text = label_text
	settings.add_child(label)

func _send_profile() -> void:
	if nickname.visible and panel.visible:
		ready_changed.emit(ready_box.button_pressed, nickname.text,
			Catalog.ALL[weapon_choice.selected].id, color_choice.selected)

func _send_settings() -> void:
	if hazards != null:
		configure_requested.emit(mode.selected, int(duration.value) * 60, int(score_limit.value), int(rounds.value), int(max_players.value), chaos.selected, hazards.button_pressed,
			Arenas.ALL[map_choice.selected].id)
