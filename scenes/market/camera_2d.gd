
extends Camera2D

# ==================================================
# CONFIGURAÇÕES
# ==================================================

@export var map_bounds_path: NodePath

# Quanto menor o valor, mais afastada a câmera.
@export_range(0.2, 2.0, 0.05)
var camera_zoom: float = 0.7

# Suavidade opcional do acompanhamento.
@export var enable_smoothing: bool = true
@export_range(1.0, 15.0, 0.5)
var smoothing_speed: float = 6.0

var bounds_rect: Rect2


# ==================================================
# INICIALIZAÇÃO
# ==================================================

func _ready() -> void:
	make_current()

	# Configura o zoom escolhido.
	apply_camera_zoom()

	# Suaviza o acompanhamento do personagem.
	position_smoothing_enabled = enable_smoothing
	position_smoothing_speed = smoothing_speed

	# Carrega os limites do mapa.
	update_map_bounds()


# ==================================================
# ZOOM
# ==================================================

func apply_camera_zoom() -> void:
	zoom = Vector2(
		camera_zoom,
		camera_zoom
	)


# ==================================================
# LIMITES DO MAPA
# ==================================================

func update_map_bounds() -> void:
	if map_bounds_path.is_empty():
		push_warning("Camera2D: MapBounds não configurado.")
		return

	var bounds_node: Node2D = get_node_or_null(
		map_bounds_path
	) as Node2D

	if bounds_node == null:
		push_warning("Camera2D: nó MapBounds não encontrado.")
		return

	var min_point: Vector2 = Vector2.INF
	var max_point: Vector2 = -Vector2.INF
	var found_bounds: bool = false

	for child in bounds_node.get_children():
		if child is CollisionShape2D:
			if child.shape is RectangleShape2D:
				var rectangle: RectangleShape2D = child.shape

				var half_size: Vector2 = (
					rectangle.size * child.global_scale.abs()
				) / 2.0

				var global_pos: Vector2 = child.global_position

				var top_left: Vector2 = global_pos - half_size
				var bottom_right: Vector2 = global_pos + half_size

				min_point = min_point.min(top_left)
				max_point = max_point.max(bottom_right)

				found_bounds = true

	if not found_bounds:
		push_warning("Camera2D: nenhum limite retangular encontrado.")
		return

	bounds_rect = Rect2(
		min_point,
		max_point - min_point
	)

	limit_left = floori(bounds_rect.position.x)
	limit_top = floori(bounds_rect.position.y)
	limit_right = ceili(bounds_rect.end.x)
	limit_bottom = ceili(bounds_rect.end.y)

	print("Limites da câmera: ", bounds_rect)
	print("Zoom da câmera: ", zoom)
