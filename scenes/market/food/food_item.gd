extends Node2D

@export var item_name: String = "Alimento"
@export var item_texture: Texture2D
@export var respawn_time: float = 1.0

@onready var visual: Sprite2D = $Visual
@onready var name_label: Label = $NameLabel
@onready var interaction_collision: CollisionShape2D = \
	$InteractionArea/CollisionShape2D

var available: bool = true


func _ready() -> void:
	name_label.text = item_name

	if item_texture != null:
		visual.texture = item_texture
	else:
		push_warning(
			"O alimento '%s' não possui uma textura configurada."
			% item_name
		)


func interact(player: Node) -> void:
	if not available:
		return

	if not player.has_method("add_item"):
		push_warning("O objeto que interagiu não possui add_item().")
		return

	var was_added: bool = player.add_item(item_name)

	if was_added:
		collect_item()


func collect_item() -> void:
	available = false

	visual.visible = false
	name_label.visible = false
	interaction_collision.set_deferred("disabled", true)

	if respawn_time > 0.0:
		await get_tree().create_timer(respawn_time).timeout
		respawn_item()


func respawn_item() -> void:
	available = true

	visual.visible = true
	name_label.visible = true
	interaction_collision.set_deferred("disabled", false)
