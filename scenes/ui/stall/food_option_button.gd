class_name FoodOptionButton
extends VBoxContainer


signal food_selected(food: FoodData)


@onready var icon_button: TextureButton = $IconButton
@onready var name_label: Label = $NameLabel


var food_data: FoodData = null
var available: bool = true


func _ready() -> void:
	# O próprio FoodOptionButton receberá o drag.
	mouse_filter = Control.MOUSE_FILTER_STOP

	# O botão continua exibindo o alimento,
	# mas não inicia mais a coleta por clique.
	icon_button.mouse_filter = Control.MOUSE_FILTER_IGNORE


func setup(
	data: FoodData,
	show_name: bool = false
) -> void:
	food_data = data

	if food_data == null:
		available = false
		icon_button.disabled = true
		name_label.visible = false
		return

	icon_button.texture_normal = food_data.icon
	icon_button.tooltip_text = food_data.item_name

	name_label.text = food_data.item_name
	name_label.visible = show_name

	set_available(true)


func set_available(
	value: bool
) -> void:
	available = value

	# Não usamos mais "disabled" para controlar
	# o clique, mas mantemos o estado visual.
	icon_button.disabled = not available

	mouse_filter = (
		Control.MOUSE_FILTER_STOP
		if available
		else Control.MOUSE_FILTER_IGNORE
	)


# =========================================================
# DRAG AND DROP
# =========================================================

func _get_drag_data(
	_at_position: Vector2
) -> Variant:
	if not available:
		return null

	if food_data == null:
		return null

	if food_data.icon == null:
		return null

	var preview := TextureRect.new()

	preview.texture = food_data.icon

	preview.custom_minimum_size = Vector2(
		72.0,
		72.0
	)

	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE

	preview.stretch_mode = (
		TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	)

	# Faz o sprite acompanhar o cursor/dedo
	# aproximadamente pelo centro.
	preview.position = Vector2(
		-36.0,
		-36.0
	)

	set_drag_preview(preview)

	return {
		"type": "food",
		"food": food_data,
		"source": self
	}
