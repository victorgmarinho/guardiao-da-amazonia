extends CanvasLayer

@export var target_path: NodePath = ^".."
@export var bubble_offset: Vector2 = Vector2(0, 105)

@onready var target: Node2D = get_node_or_null(target_path)
@onready var tip_bubble: PanelContainer = $TipBubble


func _ready() -> void:
	layer = 10
	tip_bubble.visible = false


func _process(_delta: float) -> void:
	if not is_instance_valid(target):
		return

	if not tip_bubble.visible:
		return

	var screen_position: Vector2 = (
		get_viewport().get_canvas_transform()
		* target.global_position
	)

	tip_bubble.position = (
		screen_position
		- tip_bubble.size / 2.0
		+ Vector2(0, -tip_bubble.size.y)
		+ bubble_offset
	)
