extends CanvasLayer

const Catalog = preload("res://resources/weapons/catalog.gd")

signal host_requested(port: int)
signal join_requested(address: String, port: int)
signal leave_requested

var panel: PanelContainer
var title: Label
var address: LineEdit
var port: SpinBox
var host_button: Button
var join_button: Button
var leave_button: Button
var status: Label
var weapon_selection: OptionButton

func _ready() -> void:
	panel = PanelContainer.new()
	panel.position = Vector2(24, 24)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 9)
	add_child(panel)
	panel.add_child(margin)
	margin.add_child(column)

	title = Label.new()
	title.text = "Steel & Chaos"
	title.add_theme_font_size_override("font_size", 26)
	column.add_child(title)

	address = LineEdit.new()
	address.text = "127.0.0.1"
	address.placeholder_text = "IP do host"
	address.tooltip_text = "Em outro computador, use o IP mostrado no lobby do host."
	address.custom_minimum_size.x = 240.0
	column.add_child(address)

	var port_row := HBoxContainer.new()
	var port_label := Label.new()
	port_label.text = "Porta UDP"
	port_row.add_child(port_label)
	port = SpinBox.new()
	port.min_value = 1024
	port.max_value = 65535
	port.value = 7000
	port_row.add_child(port)
	column.add_child(port_row)

	var weapon_label := Label.new()
	weapon_label.text = "Arma"
	column.add_child(weapon_label)
	weapon_selection = OptionButton.new()
	for weapon in Catalog.ALL:
		weapon_selection.add_item(weapon.display_name)
		weapon_selection.get_popup().set_item_tooltip(weapon_selection.item_count - 1, weapon.description)
	column.add_child(weapon_selection)

	host_button = Button.new()
	host_button.text = "Criar partida"
	host_button.pressed.connect(func() -> void: host_requested.emit(int(port.value)))
	column.add_child(host_button)
	join_button = Button.new()
	join_button.text = "Entrar"
	join_button.pressed.connect(func() -> void: join_requested.emit(address.text.strip_edges(), int(port.value)))
	column.add_child(join_button)
	leave_button = Button.new()
	leave_button.text = "Sair da partida"
	leave_button.pressed.connect(func() -> void: leave_requested.emit())
	column.add_child(leave_button)

	status = Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(status)
	show_menu("")

func selected_weapon() -> StringName:
	return Catalog.ALL[weapon_selection.selected].id

func show_menu(message: String, connecting: bool = false) -> void:
	panel.show()
	address.editable = not connecting
	port.editable = not connecting
	weapon_selection.disabled = connecting
	host_button.disabled = connecting
	join_button.disabled = connecting
	leave_button.visible = connecting
	status.text = message
	status.visible = not message.is_empty()
