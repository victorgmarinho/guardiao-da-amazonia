class_name SelectionBasket
extends PanelContainer

signal food_dropped(food: FoodData, source: FoodOptionButton)
signal inventory_food_pressed(index: int, food: FoodData)

const SLOT_SIZE := Vector2(72.0, 72.0)
const SLOT_SPACING: int = 8
const SLOT_PADDING: float = 8.0

@onready var selection_slots: HBoxContainer = $SelectionSlots

var can_receive: bool = true


func _ready() -> void:
	# O painel principal continua recebendo alimentos arrastados.
	mouse_filter = Control.MOUSE_FILTER_STOP

	# Permite que os botões internos recebam toques e que a área
	# continue funcionando como destino de drag and drop.
	selection_slots.mouse_filter = Control.MOUSE_FILTER_PASS
	selection_slots.alignment = BoxContainer.ALIGNMENT_CENTER
	selection_slots.add_theme_constant_override("separation", SLOT_SPACING)


# Verifica se um alimento da prateleira pode ser solto na cesta.
func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	if not can_receive:
		return false

	if not data is Dictionary:
		return false

	if data.get("type", "") != "food":
		return false

	if not data.get("food") is FoodData:
		return false

	var source: Variant = data.get("source")
	if not is_instance_valid(source):
		return false

	if not source is FoodOptionButton:
		return false

	return source.available


# A barraca realiza a coleta após receber o alimento arrastado.
func _drop_data(at_position: Vector2, data: Variant) -> void:
	if not _can_drop_data(at_position, data):
		return

	var food: FoodData = data["food"]
	var source: FoodOptionButton = data["source"]
	food_dropped.emit(food, source)


# Atualiza os espaços da mochila. Cada alimento agora é clicável:
# tocar no ícone solicita a devolução à barraca aberta.
func update_slots(items: Array[FoodData], capacity: int) -> void:
	for child in selection_slots.get_children():
		selection_slots.remove_child(child)
		child.queue_free()

	for index in range(capacity):
		var food: FoodData = null
		if index < items.size():
			food = items[index]

		var slot := Button.new()
		slot.name = "BasketSlot%d" % (index + 1)
		slot.custom_minimum_size = SLOT_SIZE
		slot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slot.focus_mode = Control.FOCUS_NONE
		slot.mouse_filter = Control.MOUSE_FILTER_PASS
		slot.text = ""
		slot.disabled = food == null

		var has_food: bool = food != null and food.icon != null
		slot.add_theme_stylebox_override("normal", _make_slot_style(has_food, "normal"))
		slot.add_theme_stylebox_override("hover", _make_slot_style(has_food, "hover"))
		slot.add_theme_stylebox_override("pressed", _make_slot_style(has_food, "pressed"))
		slot.add_theme_stylebox_override("disabled", _make_slot_style(false, "disabled"))

		if food != null:
			slot.tooltip_text = "Devolver %s à barraca" % food.item_name
			slot.pressed.connect(_on_inventory_slot_pressed.bind(index, food))
		else:
			slot.tooltip_text = "Espaço vazio"

		selection_slots.add_child(slot)

		if has_food:
			var icon := TextureRect.new()
			icon.name = "FoodIcon"
			icon.texture = food.icon
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			icon.offset_left = SLOT_PADDING
			icon.offset_top = SLOT_PADDING
			icon.offset_right = -SLOT_PADDING
			icon.offset_bottom = -SLOT_PADDING
			slot.add_child(icon)


func _on_inventory_slot_pressed(index: int, food: FoodData) -> void:
	if food == null:
		return

	inventory_food_pressed.emit(index, food)


# Mantém o estilo pixel art e destaca o espaço ao tocar/pressionar.
func _make_slot_style(filled: bool, state: String = "normal") -> StyleBoxFlat:
	var style := StyleBoxFlat.new()

	match state:
		"hover":
			style.bg_color = Color("#385847") if filled else Color("#263C32")
			style.border_color = Color("#E0BE7A")
			style.set_border_width_all(2)
		"pressed":
			style.bg_color = Color("#263F31") if filled else Color("#20342B")
			style.border_color = Color("#F0D28E")
			style.set_border_width_all(3)
		"disabled":
			style.bg_color = Color("#233630")
			style.border_color = Color("#5E7568")
			style.set_border_width_all(1)
		_:
			style.bg_color = Color("#2D463E") if filled else Color("#233630")
			style.border_color = Color("#C7A16C") if filled else Color("#5E7568")
			style.set_border_width_all(2 if filled else 1)

	style.set_corner_radius_all(4)
	style.set_content_margin_all(SLOT_PADDING)
	return style
