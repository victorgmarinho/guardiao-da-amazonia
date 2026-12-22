
class_name SpeechBubble
extends Control

enum BubbleMode {
	DIALOGUE,
	ORDER
}

@export var bubble_mode: BubbleMode = BubbleMode.DIALOGUE

@onready var bubble_background: NinePatchRect = $BubbleBackground
@onready var dialogue_label: Label = $DialogueLabel
@onready var food_icons: HBoxContainer = $FoodIcons


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	bubble_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dialogue_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	food_icons.mouse_filter = Control.MOUSE_FILTER_IGNORE

	hide_bubble()


# ==================================================
# DIÁLOGOS
# ==================================================

func show_dialogue(message: String) -> void:
	bubble_mode = BubbleMode.DIALOGUE

	dialogue_label.visible = true
	food_icons.visible = false

	dialogue_label.text = message

	visible = true


# ==================================================
# PEDIDOS
# ==================================================

func show_order(icons: Array[Texture2D]) -> void:
	bubble_mode = BubbleMode.ORDER

	dialogue_label.visible = false
	food_icons.visible = true

	clear_food_icons()

	for texture in icons:
		if texture == null:
			continue

		var icon := TextureRect.new()

		icon.texture = texture
		icon.custom_minimum_size = Vector2(36, 36)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE

		food_icons.add_child(icon)

	visible = true


func clear_food_icons() -> void:
	for child in food_icons.get_children():
		food_icons.remove_child(child)
		child.queue_free()


# ==================================================
# VISIBILIDADE
# ==================================================

func hide_bubble() -> void:
	visible = false
