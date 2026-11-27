extends CanvasLayer

const Catalog = preload("res://resources/weapons/catalog.gd")
const HubStyle = preload("res://ui/hub_skin.gd")

signal host_requested(port: int)
signal join_requested(address: String, port: int)
signal leave_requested

var panel: Control
var address: LineEdit
var port: SpinBox
var host_button: Button
var join_button: Button
var leave_button: Button
var status: Label
var weapon_selection: OptionButton
var card: Panel
var card_title: Label
var subtitle: Label
var actions: HBoxContainer
var create_tab: Button
var join_tab: Button
var address_label: Label
var address_help: Label
var fields: VBoxContainer
var returning := false
var joining := false
var connecting_now := false

func _ready() -> void:
	panel = HubStyle.canvas(self)
	card = Panel.new()
	card.add_theme_stylebox_override("panel", HubStyle.frame(HubStyle.PANEL, HubStyle.BORDER, 15, 25, 23))
	panel.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 11)
	card.add_child(column)
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.offset_left = 25.0
	column.offset_top = 23.0
	column.offset_right = -25.0
	column.offset_bottom = -23.0
	column.add_child(HubStyle.label("SCORPION BITS", 14, HubStyle.GOLD))
	card_title = HubStyle.label("Steel & Chaos", 37, HubStyle.TEXT, true)
	column.add_child(card_title)
	subtitle = HubStyle.label("Multiplayer em rede local", 16, HubStyle.MUTED)
	column.add_child(subtitle)
	column.add_child(HubStyle.rule())

	actions = HBoxContainer.new()
	column.add_child(actions)
	create_tab = HubStyle.button("Criar", &"ModeButton")
	join_tab = HubStyle.button("Entrar por IP", &"ModeButton")
	var tabs := ButtonGroup.new()
	for tab in [create_tab, join_tab]:
		tab.toggle_mode = true
		tab.button_group = tabs
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		actions.add_child(tab)
	create_tab.pressed.connect(func() -> void: _select(false))
	join_tab.pressed.connect(func() -> void: _select(true))

	fields = VBoxContainer.new()
	column.add_child(fields)
	address_label = HubStyle.label("IP do host", 15, HubStyle.MUTED)
	fields.add_child(address_label)
	address = LineEdit.new()
	address.text = "127.0.0.1"
	address.placeholder_text = "Ex. 192.168.1.20"
	address.text_submitted.connect(func(_value: String) -> void: _join())
	fields.add_child(address)
	address_help = HubStyle.label("Em outro PC, use o IP exibido no lobby do host.", 13, HubStyle.MUTED)
	address_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fields.add_child(address_help)

	var port_row := HBoxContainer.new()
	var port_label := HubStyle.label("Porta UDP", 15, HubStyle.MUTED)
	port_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	port_row.add_child(port_label)
	port = SpinBox.new()
	port.min_value = 1024
	port.max_value = 65535
	port.value = 7000
	port.custom_minimum_size.x = 110.0
	port_row.add_child(port)
	fields.add_child(port_row)
	fields.add_child(HubStyle.label("Arma inicial", 15, HubStyle.MUTED))
	weapon_selection = OptionButton.new()
	for weapon in Catalog.ALL:
		weapon_selection.add_item(weapon.display_name)
		weapon_selection.get_popup().set_item_tooltip(weapon_selection.item_count - 1, weapon.description)
	fields.add_child(weapon_selection)

	status = HubStyle.label("", 15, HubStyle.GOLD)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(status)
	host_button = HubStyle.button("Criar partida", &"PrimaryButton")
	host_button.pressed.connect(func() -> void: host_requested.emit(int(port.value)))
	column.add_child(host_button)
	join_button = HubStyle.button("Entrar na partida", &"PrimaryButton")
	join_button.pressed.connect(_join)
	column.add_child(join_button)
	leave_button = HubStyle.button("Cancelar conexão", &"QuietButton")
	leave_button.pressed.connect(func() -> void: leave_requested.emit())
	column.add_child(leave_button)
	get_viewport().size_changed.connect(_layout)
	show_menu("")

func _layout() -> void:
	var screen := get_viewport().get_visible_rect().size
	var height := 505.0 if joining else 405.0
	if returning:
		height = 230.0
	elif status.visible:
		height += 56.0
	if connecting_now and not returning:
		height += 50.0
	card.size = Vector2(minf(385.0, screen.x - 32.0), height)
	card.position = Vector2(clampf(screen.x * 0.055, 18.0, 64.0), maxf(16.0, (screen.y - card.size.y) * 0.47))

func _join() -> void:
	if joining and not connecting_now and not returning:
		join_requested.emit(address.text.strip_edges(), int(port.value))

func _select(show_join: bool) -> void:
	joining = show_join
	create_tab.set_pressed_no_signal(not joining)
	join_tab.set_pressed_no_signal(joining)
	address_label.visible = joining
	address.visible = joining
	address_help.visible = joining
	host_button.visible = not returning and not joining
	join_button.visible = not returning and joining
	_layout()

func selected_weapon() -> StringName:
	return Catalog.ALL[weapon_selection.selected].id

func show_menu(message: String, connecting: bool = false) -> void:
	returning = false
	connecting_now = connecting
	panel.show()
	card_title.text = "Steel & Chaos"
	subtitle.text = "Multiplayer em rede local"
	actions.show()
	fields.show()
	create_tab.disabled = connecting
	join_tab.disabled = connecting
	address.editable = not connecting
	port.editable = not connecting
	weapon_selection.disabled = connecting
	host_button.disabled = connecting
	join_button.disabled = connecting
	leave_button.visible = connecting
	leave_button.text = "Cancelar conexão"
	status.text = message
	status.visible = not message.is_empty()
	_select(joining or connecting)

func show_pause() -> void:
	returning = true
	panel.show()
	card_title.text = "Pausa local"
	subtitle.text = "A partida continua. Esc para voltar."
	actions.hide()
	fields.hide()
	status.hide()
	host_button.hide()
	join_button.hide()
	leave_button.text = "Sair da partida"
	leave_button.show()
	_layout()
