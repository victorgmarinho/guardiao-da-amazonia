class_name Player
extends CharacterBody2D


signal inventory_changed(items: Array[FoodData])
signal inventory_selection_changed(indices: Array[int])


# =========================================================
# CONFIGURAÇÕES
# =========================================================

@export var speed: float = 250.0
@export var inventory_limit: int = 3


# =========================================================
# ESTADO
# =========================================================

var controls_enabled: bool = true

var inventory: Array[FoodData] = []

# Agora podemos selecionar vários slots.
var selected_inventory_indices: Array[int] = []

var last_direction: Vector2 = Vector2.DOWN


# =========================================================
# REFERÊNCIAS
# =========================================================

@onready var interaction_detector: Area2D = \
	$InteractionDetector

@onready var interaction_hint: Label = \
	$InteractionHint

@onready var animated_sprite: AnimatedSprite2D = \
	$AnimatedSprite2D


# =========================================================
# MOVIMENTAÇÃO
# =========================================================

func _physics_process(_delta: float) -> void:
	if not controls_enabled:
		velocity = Vector2.ZERO

		play_idle_animation()

		update_interaction_hint()

		return

	var direction: Vector2 = Input.get_vector(
		"move_left",
		"move_right",
		"move_up",
		"move_down"
	)

	velocity = direction * speed

	if direction != Vector2.ZERO:
		last_direction = direction

		play_walk_animation(
			direction
		)
	else:
		play_idle_animation()

	move_and_slide()

	update_interaction_hint()


func play_walk_animation(
	direction: Vector2
) -> void:
	if absf(direction.x) > absf(direction.y):
		animated_sprite.flip_h = \
			direction.x < 0.0

		animated_sprite.play(
			"walk_side"
		)

	elif direction.y > 0.0:
		animated_sprite.flip_h = false

		animated_sprite.play(
			"walk_down"
		)

	else:
		animated_sprite.flip_h = false

		animated_sprite.play(
			"walk_up"
		)


func play_idle_animation() -> void:
	if absf(last_direction.x) > absf(last_direction.y):
		animated_sprite.flip_h = \
			last_direction.x < 0.0

		animated_sprite.play(
			"idle_side"
		)

	elif last_direction.y > 0.0:
		animated_sprite.flip_h = false

		animated_sprite.play(
			"idle_down"
		)

	else:
		animated_sprite.flip_h = false

		animated_sprite.play(
			"idle_up"
		)


# =========================================================
# INTERAÇÃO
# =========================================================

func _unhandled_input(
	event: InputEvent
) -> void:
	if not controls_enabled:
		return

	if event.is_action_pressed(
		"interact"
	):
		try_interact()



# =========================================================
# INTERAÇÃO COM O OBJETO MAIS PRÓXIMO
# =========================================================

func get_closest_interactable() -> Node:
	var nearby_areas: Array[Area2D] = \
		interaction_detector.get_overlapping_areas()

	var closest_target: Node = null
	var closest_distance: float = INF

	for area in nearby_areas:
		if not is_instance_valid(area):
			continue

		var target: Node = area.get_parent()

		if not is_instance_valid(target):
			continue

		if not target.has_method("interact"):
			continue

		var distance: float = \
			global_position.distance_squared_to(
				area.global_position
			)

		if distance < closest_distance:
			closest_distance = distance
			closest_target = target

	return closest_target



# =========================================================
# INDICADOR DE INTERAÇÃO
# =========================================================

func update_interaction_hint() -> void:
	# Oculta permanentemente o texto "Interagir".
	# A interação com clientes e barracas continua funcionando.
	interaction_hint.visible = false


func try_interact() -> void:
	if not controls_enabled:
		return

	var target: Node = \
		get_closest_interactable()

	if target == null:
		return

	target.interact(self)


# =========================================================
# INVENTÁRIO
# =========================================================

func add_food(
	food: FoodData
) -> bool:
	if food == null:
		push_warning(
			"Tentativa de adicionar um FoodData vazio."
		)

		return false

	if (
		inventory_limit > 0
		and inventory.size() >= inventory_limit
	):
		print(
			"A mochila está cheia!"
		)

		return false

	inventory.append(
		food
	)

	emit_inventory_changed()

	print(
		"Item coletado: ",
		food.item_name,
		" | Deteriorado: ",
		food.is_spoiled
	)

	return true


# Compatibilidade com códigos antigos.
func add_item(
	item_name: String
) -> bool:
	var temporary_food: FoodData = \
		FoodData.new()

	temporary_food.item_name = \
		item_name

	temporary_food.is_spoiled = false

	return add_food(
		temporary_food
	)


func emit_inventory_changed() -> void:
	inventory_changed.emit(
		get_inventory_copy()
	)


func get_inventory_copy() -> Array[FoodData]:
	var inventory_copy: Array[FoodData] = []

	inventory_copy.append_array(
		inventory
	)

	return inventory_copy


func get_inventory_names() -> Array[String]:
	var item_names: Array[String] = []

	for food in inventory:
		if food == null:
			continue

		item_names.append(
			food.item_name
		)

	return item_names


# =========================================================
# SELEÇÃO DA MOCHILA
# =========================================================

func toggle_inventory_item_selection(
	index: int
) -> void:
	if (
		index < 0
		or index >= inventory.size()
	):
		return

	if index in selected_inventory_indices:
		selected_inventory_indices.erase(
			index
		)
	else:
		selected_inventory_indices.append(
			index
		)

	selected_inventory_indices.sort()

	emit_inventory_selection_changed()


func select_inventory_item(
	index: int
) -> void:
	if (
		index < 0
		or index >= inventory.size()
	):
		return

	if index in selected_inventory_indices:
		return

	selected_inventory_indices.append(
		index
	)

	selected_inventory_indices.sort()

	emit_inventory_selection_changed()


func deselect_inventory_item(
	index: int
) -> void:
	if index not in selected_inventory_indices:
		return

	selected_inventory_indices.erase(
		index
	)

	emit_inventory_selection_changed()


func clear_inventory_selection() -> void:
	if selected_inventory_indices.is_empty():
		return

	selected_inventory_indices.clear()

	emit_inventory_selection_changed()


func emit_inventory_selection_changed() -> void:
	inventory_selection_changed.emit(
		get_selected_inventory_indices()
	)


func get_selected_inventory_indices() -> Array[int]:
	var indices_copy: Array[int] = []

	indices_copy.append_array(
		selected_inventory_indices
	)

	return indices_copy


func get_selected_inventory_count() -> int:
	return selected_inventory_indices.size()


func is_inventory_item_selected(
	index: int
) -> bool:
	return (
		index in selected_inventory_indices
	)


func get_selected_inventory_items() -> Array[FoodData]:
	var selected_items: Array[FoodData] = []

	for index in selected_inventory_indices:
		if (
			index < 0
			or index >= inventory.size()
		):
			continue

		var food: FoodData = \
			inventory[index]

		if food == null:
			continue

		selected_items.append(
			food
		)

	return selected_items


# =========================================================
# SELEÇÃO ÚNICA
# Usada pela devolução para a barraca.
# =========================================================

func get_selected_inventory_index() -> int:
	if selected_inventory_indices.size() != 1:
		return -1

	return selected_inventory_indices[0]


func get_selected_inventory_item() -> FoodData:
	var selected_index: int = \
		get_selected_inventory_index()

	if selected_index == -1:
		return null

	if selected_index >= inventory.size():
		return null

	return inventory[
		selected_index
	]


func remove_selected_inventory_item() -> FoodData:
	var selected_index: int = \
		get_selected_inventory_index()

	if selected_index == -1:
		return null

	if selected_index >= inventory.size():
		return null

	var removed_food: FoodData = \
		inventory[
			selected_index
		]

	selected_inventory_indices.clear()

	inventory.remove_at(
		selected_index
	)

	emit_inventory_selection_changed()

	emit_inventory_changed()

	print(
		"Item removido da mochila: ",
		removed_food.item_name
	)

	return removed_food


# =========================================================
# VERIFICAÇÃO DO PEDIDO
# =========================================================

func get_missing_items(
	required_items: Array[String]
) -> Array[String]:
	var available_names: Array[String] = \
		get_inventory_names()

	var missing_items: Array[String] = []

	for required_name in required_items:
		if required_name in available_names:
			available_names.erase(
				required_name
			)
		else:
			missing_items.append(
				required_name
			)

	return missing_items


func has_items(
	required_items: Array[String]
) -> bool:
	return get_missing_items(
		required_items
	).is_empty()


# Mantida para compatibilidade.
func get_items_for_order(
	required_items: Array[String]
) -> Array[FoodData]:
	var available_items: Array[FoodData] = \
		get_inventory_copy()

	var selected_items: Array[FoodData] = []

	for required_name in required_items:
		var found_index: int = -1

		for index in range(
			available_items.size()
		):
			var food: FoodData = \
				available_items[index]

			if (
				food != null
				and food.item_name == required_name
			):
				found_index = index

				break

		if found_index == -1:
			return []

		selected_items.append(
			available_items[
				found_index
			]
		)

		available_items.remove_at(
			found_index
		)

	return selected_items


# =========================================================
# REMOÇÃO DE ITENS
# =========================================================

func remove_food_items(
	items_to_remove: Array[FoodData]
) -> void:
	# A seleção deixa de existir após uma entrega.
	clear_inventory_selection()

	for food in items_to_remove:
		var item_index: int = \
			inventory.find(
				food
			)

		if item_index != -1:
			inventory.remove_at(
				item_index
			)

	emit_inventory_changed()


func remove_item_at(
	index: int
) -> FoodData:
	if (
		index < 0
		or index >= inventory.size()
	):
		return null

	var removed_food: FoodData = \
		inventory[index]

	clear_inventory_selection()

	inventory.remove_at(
		index
	)

	emit_inventory_changed()

	return removed_food


# Compatibilidade.
func remove_items(
	item_names: Array[String]
) -> void:
	var items_to_remove: Array[FoodData] = \
		get_items_for_order(
			item_names
		)

	remove_food_items(
		items_to_remove
	)


func clear_inventory() -> void:
	clear_inventory_selection()

	inventory.clear()

	emit_inventory_changed()


# =========================================================
# INFORMAÇÕES
# =========================================================

func get_inventory_count() -> int:
	return inventory.size()


func get_inventory_capacity() -> int:
	return inventory_limit


# =========================================================
# CONTROLES
# =========================================================

func set_controls_enabled(
	enabled: bool
) -> void:
	controls_enabled = enabled

	if not controls_enabled:
		velocity = Vector2.ZERO

		interaction_hint.visible = false

		play_idle_animation()
