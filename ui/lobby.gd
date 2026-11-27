extends CanvasLayer

signal ready_changed(is_ready: bool, nickname: String, weapon_id: StringName, color_index: int, team: int)
signal configure_requested(mode: int, duration: int, score_limit: int, rounds: int, max_players: int, chaos_level: int, hazards_enabled: bool, arena_id: StringName, friendly_fire: bool)
signal advance_requested
signal leave_requested

const HubStyle = preload("res://ui/hub_skin.gd")
const Arenas = preload("res://resources/arenas/catalog.gd")
const Catalog = preload("res://resources/weapons/catalog.gd")
const CHAOS_NAMES := ["Low", "Normal", "High", "Absolute Chaos"]
const COLOR_NAMES := ["Azul", "Vermelho", "Amarelo", "Verde", "Roxo", "Rosa", "Turquesa", "Laranja"]
const Flow = preload("res://systems/match_flow.gd")

var panel: Control
var card: PanelContainer
var map_card: Panel
var map_title: Label
var map_description: Label
var heading: Label
var info: Label
var roster: VBoxContainer
var host_endpoint: Label
var nickname: LineEdit
var loadout: GridContainer
var weapon_choice: OptionButton
var color_choice: OptionButton
var color_label: Label
var team_choice: OptionButton
var team_label: Label
var mode: OptionButton
var duration: SpinBox
var score_limit: SpinBox
var rounds: SpinBox
var max_players: SpinBox
var chaos: OptionButton
var hazards: CheckButton
var friendly_fire: CheckButton
var map_choice: OptionButton
var settings: GridContainer
var advance_button: Button
var start_hint: Label
var player_page: VBoxContainer
var options_page: VBoxContainer
var tabs: HBoxContainer
var players_tab: Button
var options_tab: Button
var viewing_options := false
var in_lobby := false
var is_host := false
var local_ready := false
var can_start := false

func _ready() -> void:
	panel = HubStyle.canvas(self)
	card = PanelContainer.new()
	card.add_theme_stylebox_override("panel", HubStyle.frame(HubStyle.PANEL, HubStyle.BORDER, 15, 20, 17))
	panel.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	card.add_child(column)
	column.add_child(HubStyle.label("STEEL & CHAOS", 14, HubStyle.GOLD, true))
	heading = HubStyle.label("", 31, HubStyle.TEXT, true)
	column.add_child(heading)
	info = HubStyle.label("", 14, HubStyle.MUTED)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(info)
	column.add_child(HubStyle.rule())

	tabs = HBoxContainer.new()
	column.add_child(tabs)
	players_tab = HubStyle.button("Jogadores", &"ModeButton")
	options_tab = HubStyle.button("Configuração", &"ModeButton")
	var group := ButtonGroup.new()
	for tab in [players_tab, options_tab]:
		tab.toggle_mode = true
		tab.button_group = group
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tabs.add_child(tab)
	players_tab.pressed.connect(func() -> void: _select_page(false))
	options_tab.pressed.connect(func() -> void: _select_page(true))

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size.y = 68.0
	column.add_child(scroll)
	var pages := VBoxContainer.new()
	pages.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(pages)
	player_page = VBoxContainer.new()
	pages.add_child(player_page)
	options_page = VBoxContainer.new()
	pages.add_child(options_page)

	host_endpoint = HubStyle.label("", 13, HubStyle.MUTED)
	host_endpoint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	player_page.add_child(host_endpoint)
	roster = VBoxContainer.new()
	roster.add_theme_constant_override("separation", 5)
	player_page.add_child(roster)
	player_page.add_child(HubStyle.rule())
	nickname = LineEdit.new()
	nickname.placeholder_text = "Seu apelido"
	nickname.max_length = 20
	nickname.text_submitted.connect(func(_value: String) -> void: _send_profile())
	nickname.focus_exited.connect(_send_profile)
	player_page.add_child(nickname)
	loadout = GridContainer.new()
	loadout.columns = 2
	player_page.add_child(loadout)
	var weapon_label := Label.new()
	weapon_label.text = "Arma"
	loadout.add_child(weapon_label)
	weapon_choice = OptionButton.new()
	for weapon in Catalog.ALL:
		weapon_choice.add_item(weapon.display_name)
	loadout.add_child(weapon_choice)
	color_label = Label.new()
	color_label.text = "Cor"
	loadout.add_child(color_label)
	color_choice = OptionButton.new()
	for color in COLOR_NAMES:
		color_choice.add_item(color)
	loadout.add_child(color_choice)
	team_label = HubStyle.label("Equipe", 16)
	loadout.add_child(team_label)
	team_choice = OptionButton.new()
	team_choice.add_item("Automática")
	for side in Flow.TEAM_NAMES:
		team_choice.add_item(side)
	team_choice.item_selected.connect(func(_index: int) -> void: _send_profile())
	loadout.add_child(team_choice)
	weapon_choice.item_selected.connect(func(_index: int) -> void: _send_profile())
	color_choice.item_selected.connect(func(_index: int) -> void: _send_profile())
	settings = GridContainer.new()
	settings.columns = 2
	options_page.add_child(settings)
	_setting_label("Arena")
	map_choice = OptionButton.new()
	for arena in Arenas.ALL:
		map_choice.add_item(arena.display_name)
		map_choice.get_popup().set_item_tooltip(map_choice.item_count - 1, arena.description)
	map_choice.item_selected.connect(func(_index: int) -> void: _send_settings())
	settings.add_child(map_choice)
	_setting_label("Modo")
	mode = OptionButton.new()
	for name in Flow.MODE_NAMES:
		mode.add_item(name)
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
	_setting_label("Fogo amigo")
	friendly_fire = CheckButton.new()
	friendly_fire.toggled.connect(func(_active: bool) -> void: _send_settings())
	settings.add_child(friendly_fire)
	column.add_child(HubStyle.rule())
	start_hint = HubStyle.label("", 14, HubStyle.MUTED)
	start_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(start_hint)
	var footer := HBoxContainer.new()
	column.add_child(footer)
	advance_button = HubStyle.button("Estou pronto", &"PrimaryButton")
	advance_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	advance_button.pressed.connect(_press_primary)
	footer.add_child(advance_button)
	var leave := HubStyle.button("Sair da sessão", &"QuietButton")
	leave.pressed.connect(func() -> void: leave_requested.emit())
	footer.add_child(leave)

	map_card = Panel.new()
	map_card.add_theme_stylebox_override("panel", HubStyle.frame(HubStyle.PANEL, HubStyle.BORDER, 12, 18, 13))
	panel.add_child(map_card)
	var map_details := VBoxContainer.new()
	map_details.add_theme_constant_override("separation", 5)
	map_card.add_child(map_details)
	map_details.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	map_details.offset_left = 18.0
	map_details.offset_top = 13.0
	map_details.offset_right = -18.0
	map_details.offset_bottom = -13.0
	map_details.add_child(HubStyle.label("ARENA DA PARTIDA", 13, HubStyle.GOLD))
	map_title = HubStyle.label("", 29, HubStyle.TEXT, true)
	map_details.add_child(map_title)
	map_description = HubStyle.label("", 14, HubStyle.MUTED)
	map_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	map_details.add_child(map_description)
	get_viewport().size_changed.connect(_layout)
	panel.hide()
	_layout()

func _layout() -> void:
	var screen := get_viewport().get_visible_rect().size
	var margin := clampf(screen.x * 0.035, 14.0, 38.0)
	card.position = Vector2(margin, margin)
	card.size = Vector2(minf(455.0, screen.x - margin * 2.0), maxf(320.0, screen.y - margin * 2.0))
	map_card.visible = screen.x >= 845.0
	if map_card.visible:
		map_card.size = Vector2(minf(340.0, screen.x * 0.34), 132.0)
		map_card.position = screen - map_card.size - Vector2.ONE * margin

func _select_page(options: bool) -> void:
	viewing_options = options and in_lobby and is_host
	players_tab.set_pressed_no_signal(not viewing_options)
	options_tab.set_pressed_no_signal(viewing_options)
	player_page.visible = not viewing_options
	options_page.visible = viewing_options

func show_host_endpoint(port: int) -> void:
	var addresses := PackedStringArray()
	for interface in IP.get_local_interfaces():
		var interface_name: String = interface.name
		if interface_name.begins_with("docker") or interface_name.begins_with("br-") or interface_name.begins_with("veth"):
			continue
		for address: String in interface.addresses:
			if address.is_valid_ip_address() and not address.contains(":") \
					and not address.begins_with("127.") and not address.begins_with("169.254.") \
					and address != "0.0.0.0" and address not in addresses:
				addresses.append(address)
	var hosts := ", ".join(addresses) if not addresses.is_empty() else "Nenhum IPv4 de rede encontrado"
	host_endpoint.text = "IP do host: %s\nPorta UDP: %d" % [hosts, port]

func render(view: Dictionary, local_id: int) -> void:
	var phase: int = view.phase
	if phase == Flow.Phase.PLAYING:
		panel.hide()
		return
	in_lobby = phase == Flow.Phase.LOBBY
	is_host = local_id == 1
	host_endpoint.visible = in_lobby and is_host
	var rounds_mode := Flow.round_mode(view.mode)
	var duel: bool = view.mode == Flow.Mode.DUEL
	var teams_mode := Flow.team_mode(view.mode)
	var mode_name: String = Flow.MODE_NAMES[view.mode]
	var ready_count := 0
	for entry: Dictionary in view.players.values():
		if entry.ready:
			ready_count += 1
	var valid_size: bool = view.players.size() == 2 if duel else view.players.size() >= 2
	can_start = valid_size and ready_count == view.players.size()
	_render_roster(view, local_id)
	_select_page(viewing_options)
	tabs.visible = in_lobby and is_host
	var titles := ["Lobby", "Partida", "Fim de rodada", "Resultado final"]
	heading.text = titles[phase]
	var arena := Arenas.find(view.arena_id)
	map_title.text = arena.display_name
	map_description.text = arena.description
	_layout()
	info.text = "%s · %s · %d min" % [arena.display_name, mode_name, int(float(view.duration) / 60.0)]
	map_choice.select(Arenas.ALL.find(arena))
	for index in range(Arenas.ALL.size()):
		map_choice.set_item_disabled(index, int(view.mode) not in Arenas.ALL[index].compatible_modes)
	info.text += " · %d/%d" % [view.players.size(), view.max_players]
	if in_lobby:
		info.text += "\nMelhor de %d" % view.rounds if duel else (
			"\n%d rodadas" % view.rounds if rounds_mode else "\n%d pontos para vencer" % view.score_limit)
		if teams_mode:
			info.text += "\nEquipes balanceadas · " + ("fogo amigo ativo" if view.friendly_fire else "fogo amigo desativado")
		elif view.mode == Flow.Mode.TAVERN_BRAWL:
			info.text += "\nPunhos e objetos da Taverna"
		var event_setting := "eventos ativos" if view.hazards_enabled else "eventos desligados"
		info.text += "\n%s · %s" % [CHAOS_NAMES[view.chaos_level], event_setting]
	else:
		var winner_names := PackedStringArray()
		for id: int in view.winners:
			if view.players.has(id):
				winner_names.append(view.players[id].nickname)
		if teams_mode:
			info.text += "\nAzul %d × %d Vermelho" % [view.team_scores[0], view.team_scores[1]]
			info.text += "\nVitória da equipe " + Flow.TEAM_NAMES[view.winning_team] if view.winning_team >= 0 else "\nEmpate"
		elif winner_names.size() == 1:
			info.text += "\nVencedor: " + winner_names[0]
		else:
			info.text += "\nEmpate" + (": " + ", ".join(winner_names) if not winner_names.is_empty() else "")
	nickname.visible = in_lobby
	loadout.visible = in_lobby
	weapon_choice.disabled = view.mode == Flow.Mode.TAVERN_BRAWL
	color_label.visible = not teams_mode
	color_choice.visible = not teams_mode
	team_label.visible = teams_mode
	team_choice.visible = teams_mode
	local_ready = false
	if view.players.has(local_id):
		var me: Dictionary = view.players[local_id]
		if not nickname.has_focus():
			nickname.text = me.nickname
		local_ready = me.ready
		weapon_choice.select(Catalog.ALL.find(Catalog.find(me.weapon_id)))
		color_choice.select(me.color)
		team_choice.select(me.team_preference + 1)
	mode.select(view.mode)
	duration.set_value_no_signal(int(float(view.duration) / 60.0))
	score_limit.set_value_no_signal(view.score_limit)
	rounds.step = 2 if duel else 1
	rounds.set_value_no_signal(view.rounds)
	max_players.set_value_no_signal(view.max_players)
	chaos.select(view.chaos_level)
	hazards.set_pressed_no_signal(view.hazards_enabled)
	friendly_fire.set_pressed_no_signal(view.friendly_fire)
	friendly_fire.disabled = not teams_mode
	score_limit.editable = not rounds_mode
	rounds.editable = rounds_mode
	max_players.editable = not duel
	advance_button.visible = in_lobby or is_host
	advance_button.disabled = in_lobby and not view.players.has(local_id)
	if in_lobby:
		if is_host and can_start:
			advance_button.text = "Iniciar partida"
		else:
			advance_button.text = "Cancelar prontidão" if local_ready else "Estou pronto"
	else:
		advance_button.text = "Próxima rodada" if phase == Flow.Phase.ROUND_RESULT else "Voltar ao lobby"
	start_hint.visible = in_lobby
	if duel and not valid_size:
		start_hint.text = "Duel exige exatamente 2 jogadores."
	elif view.players.size() < 2:
		start_hint.text = "Aguardando pelo menos 2 jogadores."
	elif not can_start:
		start_hint.text = "%d de %d jogadores prontos." % [ready_count, view.players.size()]
	else:
		start_hint.text = "Todos prontos." if is_host else "Todos prontos. Aguardando o host."
	panel.show()

func _render_roster(view: Dictionary, local_id: int) -> void:
	for row in roster.get_children():
		roster.remove_child(row)
		row.queue_free()
	var ids: Array = view.players.keys()
	if not in_lobby:
		ids.sort_custom(func(a: int, b: int) -> bool: return view.scores.get(a, 0) > view.scores.get(b, 0))
	for id: int in ids:
		var entry: Dictionary = view.players[id]
		var section := PanelContainer.new()
		var stroke := HubStyle.GOLD if id == local_id else HubStyle.BORDER
		section.add_theme_stylebox_override("panel", HubStyle.frame(HubStyle.FIELD, stroke, 8, 9, 6))
		roster.add_child(section)
		var row := HBoxContainer.new()
		section.add_child(row)
		var player := VBoxContainer.new()
		player.add_theme_constant_override("separation", 0)
		player.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(player)
		var display: String = entry.nickname
		if id == 1:
			display += " · Host"
		if id == local_id:
			display += " · Você"
		var name_line := HubStyle.label(display, 15)
		name_line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		name_line.tooltip_text = display
		player.add_child(name_line)
		var details: String = entry.weapon
		if view.mode == Flow.Mode.TAVERN_BRAWL:
			details = "Punhos"
		var team: int = view.teams.get(id, -1)
		if team >= 0:
			details += " · " + Flow.TEAM_NAMES[team]
		elif in_lobby and Flow.team_mode(view.mode) and entry.team_preference >= 0:
			details += " · Prefere " + Flow.TEAM_NAMES[entry.team_preference]
		player.add_child(HubStyle.label(details, 12, HubStyle.MUTED))
		var status := "Pronto" if entry.ready else "Aguardando"
		if not in_lobby:
			status = "%d pts" % view.scores.get(id, 0)
		row.add_child(HubStyle.label(status, 14, HubStyle.READY if in_lobby and entry.ready else HubStyle.MUTED))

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

func _press_primary() -> void:
	if is_host and (not in_lobby or can_start):
		advance_requested.emit()
	elif in_lobby:
		_publish_profile(not local_ready)

func _send_profile() -> void:
	_publish_profile(local_ready)

func _publish_profile(ready: bool) -> void:
	if in_lobby and panel.visible:
		ready_changed.emit(ready, nickname.text,
			Catalog.ALL[weapon_choice.selected].id, color_choice.selected, team_choice.selected - 1)

func _send_settings() -> void:
	if friendly_fire != null:
		configure_requested.emit(mode.selected, int(duration.value) * 60, int(score_limit.value), int(rounds.value), int(max_players.value), chaos.selected, hazards.button_pressed,
			Arenas.ALL[map_choice.selected].id, friendly_fire.button_pressed)
