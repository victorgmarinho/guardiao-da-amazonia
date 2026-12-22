class_name StallMenu
extends CanvasLayer

signal food_collected(food: FoodData)

const FOOD_OPTION_SCENE: PackedScene = preload("res://scenes/ui/stall/food_option_button.tscn")
const PANEL_WIDTH: float = 1080.0
const PANEL_HEIGHT: float = 570.0
const FOOD_SIZE := Vector2(68.0, 72.0)
const FOOD_GAP := 12.0
const SAFE_PADDING: float = 24.0

@onready var root: Control = $Root
@onready var dimmer: ColorRect = $Root/Dimmer
@onready var center_container: CenterContainer = get_node_or_null("Root/SafeMargins/CenterContainer") if has_node("Root/SafeMargins/CenterContainer") else get_node("Root/CenterContainer")
@onready var stall_panel: PanelContainer = center_container.get_node("StallPanel")
@onready var content: VBoxContainer = stall_panel.get_node("MarginContainer/Content")
@onready var category_label: Label = content.get_node("CategoryLabel")
@onready var instruction_label: Label = content.get_node("InstructionLabel")
@onready var food_scroll: ScrollContainer = content.get_node("FoodScroll")
@onready var food_grid: GridContainer = food_scroll.get_node("FoodGrid")
@onready var status_label: Label = content.get_node("StatusLabel")
@onready var main_area: HBoxContainer = content.get_node("MainArea")
@onready var food_area: PanelContainer = main_area.get_node("FoodArea")
@onready var foods_container: Control = food_area.get_node("FoodsContainer")
@onready var basket_column: VBoxContainer = main_area.get_node("BasketColumn")
@onready var selection_basket: SelectionBasket = basket_column.get_node("SelectionBasket")
@onready var footer: HBoxContainer = basket_column.get_node("Footer")
@onready var inventory_label: Label = basket_column.get_node("InventoryLabel")
@onready var return_button: Button = footer.get_node("DiscardButton")
@onready var close_button: Button = footer.get_node("CloseButton")

var shelf_food_names: Dictionary = {}
var shelf_options: Array[FoodOptionButton] = []
var placement_rng := RandomNumberGenerator.new()

var current_player: Player = null
var current_stall: FoodStall = null
var is_open: bool = false
var is_animating: bool = false
var menu_tween: Tween = null
var cached_inventory: Array[FoodData] = []

func _ready() -> void:
	root.visible = false
	return_button.hide()
	return_button.disabled = true

	# Mantém o botão Fechar e oculta o antigo botão de devolução.
	close_button.pressed.connect(_play_stall_button_sfx)
	close_button.pressed.connect(_on_close_button_pressed)

	# Coleta por arrastar e devolução por toque na mochila da barraca.
	selection_basket.food_dropped.connect(_on_basket_food_dropped)
	selection_basket.inventory_food_pressed.connect(_on_inventory_food_pressed)

	get_viewport().size_changed.connect(update_responsive_layout)
	foods_container.resized.connect(_layout_foods)
	placement_rng.randomize()
	update_responsive_layout()

# O CenterContainer posiciona o painel, mas seu tamanho é definido
# pelo mínimo dos filhos. Por isso, usar apenas custom_maximum_size
# não resolvia o painel estreito.
func update_responsive_layout() -> void:
	if not is_node_ready():
		return

	var screen: Vector2 = get_viewport().get_visible_rect().size
	var safe_width: float = maxf(screen.x - SAFE_PADDING * 2.0, 320.0)
	var safe_height: float = maxf(screen.y - SAFE_PADDING * 2.0, 240.0)
	var target_width: float = minf(PANEL_WIDTH, safe_width)
	var target_height: float = minf(PANEL_HEIGHT, safe_height)

	# A dimensão é aplicada como MÍNIMA ao painel; o CenterContainer
	# não a reduz ao tamanho natural de seu conteúdo.
	stall_panel.custom_maximum_size = Vector2(-1.0, -1.0)
	stall_panel.custom_minimum_size = Vector2(target_width, target_height)
	stall_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	stall_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	content.add_theme_constant_override("separation", 10)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_area.add_theme_constant_override("separation", 16)
	main_area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_area.size_flags_vertical = Control.SIZE_EXPAND_FILL

	food_scroll.hide()
	food_scroll.custom_minimum_size = Vector2.ZERO
	food_area.show()
	food_area.custom_minimum_size = Vector2.ZERO
	food_area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	food_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	foods_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foods_container.size_flags_vertical = Control.SIZE_EXPAND_FILL

	# Evita que a coluna direita cresça a partir do texto dos botões.
	basket_column.custom_minimum_size = Vector2(minf(290.0, target_width * 0.32), 0.0)
	basket_column.size_flags_horizontal = Control.SIZE_FILL
	basket_column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	basket_column.add_theme_constant_override("separation", 12)
	selection_basket.custom_minimum_size = Vector2(0.0, 110.0)
	selection_basket.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_theme_constant_override("separation", 4)

	instruction_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inventory_label.custom_minimum_size = Vector2(0.0, 48.0)
	inventory_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inventory_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	inventory_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	
# =========================================================
# BOTOES RESPONSIVOS DA BARRACA
# =========================================================

# A devolução agora é feita tocando no alimento dentro da mochila
# exibida na própria tela da barraca.
	return_button.hide()
	return_button.disabled = true

	close_button.custom_minimum_size = Vector2(0.0, 46.0)
	close_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	close_button.add_theme_font_size_override("font_size", 25)
	inventory_label.add_theme_font_size_override("font_size", 25)

	# Adia até os containers concluírem a distribuição do espaço.
	call_deferred("_layout_foods")

func _on_close_button_pressed() -> void:
	close_menu()

func _on_inventory_food_pressed(index: int, food: FoodData) -> void:
	if not is_open or is_animating or current_player == null or current_stall == null:
		return
	if food == null:
		return

	# Confere se o botão ainda representa o item que ocupa esse índice.
	var items: Array[FoodData] = current_player.get_inventory_copy()
	if index < 0 or index >= items.size():
		return
	if items[index] != food:
		return

	# A barraca atual só aceita alimentos cadastrados nela.
	if not current_stall.accepts_food(food):
		var destination_name: String = _find_food_stall_name(food)
		if destination_name.is_empty():
			status_label.text = "%s não pertence à barraca de %s." % [food.item_name, current_stall.category_name]
		else:
			status_label.text = "%s deve ser devolvido à barraca de %s." % [food.item_name, destination_name]
		AudioManager.play_sfx("order_error")
		return

	if not has_shelf_block_for_food(food):
		status_label.text = "Não foi encontrada uma prateleira para %s." % food.item_name
		AudioManager.play_sfx("order_error")
		return

	# Remove exatamente o item tocado. Se a criação da opção na
	# prateleira falhar, o alimento é devolvido à mochila.
	var returned: FoodData = current_player.remove_item_at(index)
	if returned == null:
		status_label.text = "Não foi possível retirar o alimento da mochila."
		return

	if not return_food_to_shelf(returned):
		current_player.add_food(returned)
		status_label.text = "Não foi possível devolver o alimento."
		AudioManager.play_sfx("order_error")
		return

	status_label.text = returned.item_name + " devolvido à barraca!"
	AudioManager.play_sfx("ui_click", -6.0)
	update_inventory_label()
	update_selection_basket()


func _find_food_stall_name(food: FoodData) -> String:
	if food == null:
		return ""

	var scene_root: Node = get_tree().current_scene
	if scene_root == null or not scene_root.has_method("get_active_stalls"):
		return ""

	var active_stalls: Variant = scene_root.call("get_active_stalls")
	if not active_stalls is Array:
		return ""

	for candidate in active_stalls:
		if not candidate is FoodStall:
			continue
		if candidate == current_stall:
			continue
		var other_stall: FoodStall = candidate as FoodStall
		if other_stall.accepts_food(food):
			return other_stall.category_name

	return ""

func open_stall(stall: FoodStall, player: Player) -> void:
	if is_open or stall == null or player == null:
		return
	stop_menu_tween()
	is_open = true
	is_animating = true
	current_stall = stall
	current_player = player
	cached_inventory.clear()
	var player_items: Variant = current_player.get("inventory")
	if player_items is Array:
		for item in player_items:
			if item is FoodData:
				cached_inventory.append(item)
	connect_player_signals()
	current_player.set_controls_enabled(false)
	category_label.text = current_stall.category_name
	instruction_label.text = "Arraste da prateleira para coletar. Toque em um alimento da mochila para devolver."
	status_label.text = ""
	build_shelf()
	update_inventory_label()
	update_selection_basket()
	root.visible = true
	update_responsive_layout()
	call_deferred("_start_open_animation")

func _start_open_animation() -> void:
	if not is_open:
		return
	stall_panel.pivot_offset = stall_panel.size / 2.0
	stall_panel.scale = Vector2(0.85, 0.85)
	stall_panel.modulate.a = 0.0
	dimmer.modulate.a = 0.0
	menu_tween = create_tween().set_parallel(true)
	menu_tween.tween_property(dimmer, "modulate:a", 1.0, 0.18)
	menu_tween.tween_property(stall_panel, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	menu_tween.tween_property(stall_panel, "modulate:a", 1.0, 0.18)
	menu_tween.finished.connect(_on_open_animation_finished)

func _on_open_animation_finished() -> void:
	if is_open:
		is_animating = false

func connect_player_signals() -> void:
	if current_player == null:
		return
	if not current_player.inventory_changed.is_connected(_on_player_inventory_changed):
		current_player.inventory_changed.connect(_on_player_inventory_changed)
	if not current_player.inventory_selection_changed.is_connected(_on_player_inventory_selection_changed):
		current_player.inventory_selection_changed.connect(_on_player_inventory_selection_changed)

func disconnect_player_signals() -> void:
	if not is_instance_valid(current_player):
		return
	if current_player.inventory_changed.is_connected(_on_player_inventory_changed):
		current_player.inventory_changed.disconnect(_on_player_inventory_changed)
	if current_player.inventory_selection_changed.is_connected(_on_player_inventory_selection_changed):
		current_player.inventory_selection_changed.disconnect(_on_player_inventory_selection_changed)

func _on_player_inventory_changed(items: Array[FoodData]) -> void:
	cached_inventory = items.duplicate()
	if is_open:
		update_inventory_label()
		update_selection_basket()

func _on_player_inventory_selection_changed(_indices: Array[int]) -> void:
	if is_open:
		update_inventory_label()

func build_shelf() -> void:
	clear_shelf()
	if current_stall == null:
		return
	var foods: Array[FoodData] = current_stall.get_healthy_foods()
	for healthy_food in foods:
		if healthy_food == null:
			continue
		var key: String = current_stall.normalize_food_name(healthy_food.item_name)
		shelf_food_names[key] = true
		for food in current_stall.get_shelf_units(healthy_food):
			if food != null:
				create_food_option(food)
	call_deferred("_layout_foods")

func clear_shelf() -> void:
	shelf_food_names.clear()
	shelf_options.clear()
	for child in foods_container.get_children():
		foods_container.remove_child(child)
		child.queue_free()

func create_food_option(food: FoodData) -> FoodOptionButton:
	var option := FOOD_OPTION_SCENE.instantiate() as FoodOptionButton
	if option == null:
		return null
	foods_container.add_child(option)
	option.setup(food, false)
	option.custom_minimum_size = FOOD_SIZE
	option.size = FOOD_SIZE
	option.mouse_filter = Control.MOUSE_FILTER_STOP
	shelf_options.append(option)
	return option

# Distribuição em células embaralhadas, com pequenas variações de posição.
# Evita sobreposição excessiva e mantém os itens dentro da área visível.
func _layout_foods() -> void:
	if not is_node_ready() or not is_open:
		return

	var available_options: Array[FoodOptionButton] = []
	for option in shelf_options:
		if is_instance_valid(option) and option.available:
			available_options.append(option)
	if available_options.is_empty():
		return

	var area: Vector2 = foods_container.size
	if area.x < FOOD_SIZE.x or area.y < FOOD_SIZE.y:
		# Evita calcular posições enquanto o layout ainda vale 0 × 0.
		return

	var count: int = available_options.size()
	var max_columns: int = maxi(1, int(floor((area.x + FOOD_GAP) / (FOOD_SIZE.x + FOOD_GAP))))
	var max_rows: int = maxi(1, int(floor((area.y + FOOD_GAP) / (FOOD_SIZE.y + FOOD_GAP))))

	# Usa linhas e colunas equilibradas, em vez de empilhar
	# todos os alimentos na primeira linha.
	var cols: int = mini(max_columns, maxi(1, int(ceil(sqrt(float(count) * area.x / maxf(area.y, 1.0))))))
	var rows: int = maxi(1, int(ceil(float(count) / float(cols))))
	if rows > max_rows:
		cols = mini(max_columns, maxi(1, int(ceil(float(count) / float(max_rows)))))
		rows = maxi(1, int(ceil(float(count) / float(cols))))

	var cell_width: float = area.x / float(cols)
	var cell_height: float = area.y / float(rows)
	var slots: Array[Vector2] = []
	for i in range(count):
		var col: int = i % cols
		var row: int = int(i / cols)
		var center: Vector2 = Vector2(
			(float(col) + 0.5) * cell_width,
			(float(row) + 0.5) * cell_height
		)
		slots.append(center - FOOD_SIZE * 0.5)
	slots.shuffle()

	# Pequenas variações sem atravessar as bordas das células.
	var wiggle_x: float = maxf(0.0, minf(8.0, (cell_width - FOOD_SIZE.x) * 0.35))
	var wiggle_y: float = maxf(0.0, minf(8.0, (cell_height - FOOD_SIZE.y) * 0.35))
	for i in range(count):
		var pos: Vector2 = slots[i] + Vector2(
			placement_rng.randf_range(-wiggle_x, wiggle_x),
			placement_rng.randf_range(-wiggle_y, wiggle_y)
		)
		pos.x = clampf(pos.x, 0.0, maxf(0.0, area.x - FOOD_SIZE.x))
		pos.y = clampf(pos.y, 0.0, maxf(0.0, area.y - FOOD_SIZE.y))
		available_options[i].size = FOOD_SIZE
		available_options[i].position = pos

func _on_basket_food_dropped(food: FoodData, source: FoodOptionButton) -> void:
	if not is_open or is_animating or current_player == null:
		return
	if food == null or not is_instance_valid(source) or not source.available:
		return
	if source.food_data != food or not foods_container.is_ancestor_of(source):
		return
	var added: bool = current_player.add_food(food)
	if not added:
		status_label.text = "Mochila cheia!"
		return
	status_label.text = food.item_name + " coletado!"
	remove_selected_option(source)
	food_collected.emit(food)
	update_inventory_label()
	update_selection_basket()

func remove_selected_option(option: FoodOptionButton) -> void:
	if not is_instance_valid(option):
		return
	option.set_available(false)
	option.pivot_offset = option.size / 2.0
	var tween := option.create_tween().set_parallel(true)
	tween.tween_property(option, "modulate:a", 0.0, 0.14)
	tween.tween_property(option, "scale", Vector2(0.75, 0.75), 0.14)
	tween.finished.connect(func() -> void:
		if is_instance_valid(option):
			shelf_options.erase(option)
			option.queue_free()
			call_deferred("_layout_foods")
	)

func has_shelf_block_for_food(food: FoodData) -> bool:
	if food == null or current_stall == null:
		return false
	return shelf_food_names.has(current_stall.normalize_food_name(food.item_name))

func return_food_to_shelf(food: FoodData) -> bool:
	if not has_shelf_block_for_food(food):
		return false
	var option := create_food_option(food)
	if option == null:
		return false
	option.modulate.a = 0.0
	option.scale = Vector2(0.8, 0.8)
	call_deferred("_layout_foods")
	call_deferred("_animate_returned_option", option)
	return true

func _animate_returned_option(option: FoodOptionButton) -> void:
	if not is_instance_valid(option):
		return
	option.pivot_offset = option.size / 2.0
	var tween := option.create_tween().set_parallel(true)
	tween.tween_property(option, "modulate:a", 1.0, 0.18)
	tween.tween_property(option, "scale", Vector2.ONE, 0.18)



func update_inventory_label() -> void:
	if current_player == null:
		inventory_label.text = "Mochila: --"
		inventory_label.tooltip_text = ""
		return

	var amount: int = current_player.get_inventory_count()
	var capacity: int = current_player.get_inventory_capacity()

	inventory_label.text = (
		"Mochila: %d/%d\nToque em um alimento para devolver."
		% [amount, capacity]
	)

	inventory_label.tooltip_text = (
		"Toque em um alimento para tentar devolvê-lo "
		+ "à barraca atual."
	)


func update_selection_basket() -> void:
	if current_player == null:
		return
	selection_basket.update_slots(cached_inventory, current_player.get_inventory_capacity())

func close_menu(restore_player_controls: bool = true) -> void:
	if not is_open:
		return
	stop_menu_tween()
	is_open = false
	is_animating = true
	status_label.text = ""
	return_button.disabled = true
	var player_to_enable: Player = current_player
	menu_tween = create_tween().set_parallel(true)
	menu_tween.tween_property(dimmer, "modulate:a", 0.0, 0.15)
	menu_tween.tween_property(stall_panel, "scale", Vector2(0.8, 0.8), 0.18)
	menu_tween.tween_property(stall_panel, "modulate:a", 0.0, 0.15)
	menu_tween.finished.connect(_finish_close_menu.bind(player_to_enable, restore_player_controls))

func _finish_close_menu(player_to_enable: Player, restore_player_controls: bool) -> void:
	disconnect_player_signals()
	root.visible = false
	clear_shelf()
	cached_inventory.clear()
	current_player = null
	current_stall = null
	is_animating = false
	if restore_player_controls and is_instance_valid(player_to_enable):
		player_to_enable.set_controls_enabled(true)

func stop_menu_tween() -> void:
	if menu_tween != null and menu_tween.is_valid():
		menu_tween.kill()
	menu_tween = null

func _unhandled_input(event: InputEvent) -> void:
	if is_open and not is_animating and event.is_action_pressed("ui_cancel"):
		close_menu()
		get_viewport().set_input_as_handled()

# Som dos botões da barraca (sem alterar a coleta de alimentos).
func _play_stall_button_sfx() -> void:
	AudioManager.play_sfx("ui_click", -6.0)
