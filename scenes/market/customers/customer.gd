class_name Customer
extends CharacterBody2D

signal reached_service
signal order_completed
signal customer_exited

enum State {
	INACTIVE, ENTERING, WANDERING, SOCIALIZING, CHATTING,
	APPROACHING_CHAT, GOING_TO_SERVICE, WAITING_FOR_ORDER,
	THANKING, LEAVING
}

const THANK_FEEDBACK_DURATION: float = 4.0
const ERROR_FEEDBACK_DURATION: float = 5.5
const NORMAL_MESSAGE_DURATION: float = 5.0

# =========================================================
# CONFIGURACOES
# =========================================================
@export_category("Comportamento")
@export var is_ambient: bool = false
@export var wander_radius: float = 120.0
@export var requested_items: Array[String] = []
@export var speed: float = 90.0
@export var client_variations: Array[SpriteFrames] = []
@export var food_catalog: Array[FoodData] = []

# Moradores detectam outros a uma distancia maior que a antiga.
@export var chat_detection_radius: float = 380.0
@export var chat_start_distance: float = 56.0
@export var chat_approach_timeout: float = 1.0

# =========================================================
# REFERENCIAS
# =========================================================
@onready var client_sprite: AnimatedSprite2D = $ClientSprite
@onready var order_label: Label = $OrderLabel
@onready var message_label: Label = $MessageLabel
@onready var interaction_collision: CollisionShape2D = $InteractionArea/CollisionShape2D
@onready var speech_bubble: SpeechBubble = $SpeechBubble
@onready var navigation_agent: NavigationAgent2D = $NavigationAgent2D

# =========================================================
# ESTADO
# =========================================================
var wander_timeout: float = 0.0
var _navigation_target_set: bool = false
var _navigation_target: Vector2 = Vector2.ZERO
var initial_spawn_position: Vector2
var current_state: State = State.INACTIVE
var service_position: Vector2
var exit_position: Vector2
var completed: bool = false
var message_version: int = 0
var wander_target: Vector2
var wanders_left: int = 0
var socialize_timer: float = 0.0
var last_delivery_had_spoiled_food: bool = false
var last_delivery_had_wrong_items: bool = false
var last_missing_items: Array[String] = []
var last_spoiled_foods: Array[FoodData] = []

# Conversa entre NPCs.
var chat_partner: Customer = null
var chat_timer: float = 0.0
var chat_cooldown: float = 0.0

# Aproximacao inteligente para conversa.
var _chat_approach_partner: Customer = null
var _chat_approach_timer: float = 0.0
var _chat_approach_target: Vector2 = Vector2.ZERO
var _pending_chat_line: String = ""


# =========================================================
# INICIALIZACAO
# =========================================================
func _ready() -> void:
	add_to_group("customers")
	select_random_client()
	order_label.visible = false
	message_label.visible = false
	message_label.text = ""
	speech_bubble.hide_bubble()
	interaction_collision.disabled = true
	initial_spawn_position = global_position

	# Evasao entre NPCs: clientes ativos tem prioridade maior.
	navigation_agent.avoidance_enabled = true
	navigation_agent.radius = 28.0
	navigation_agent.neighbor_distance = 160.0
	navigation_agent.max_neighbors = 8
	navigation_agent.time_horizon_agents = 1.25
	navigation_agent.max_speed = speed
	navigation_agent.avoidance_priority = 0.35 if is_ambient else 0.85
	navigation_agent.velocity_computed.connect(_on_navigation_velocity_computed)

	if is_ambient:
		wanders_left = randi_range(2, 5)
		start_wandering()
	else:
		play_animation(&"idle")


# =========================================================
# GERENCIADOR DE DIALOGOS
# =========================================================
func _ambient_manager() -> Node:
	return get_node_or_null("/root/AmbientDialogueManager")


func _release_ambient_dialogue() -> void:
	var manager: Node = _ambient_manager()
	if manager != null:
		manager.finish_dialogue(self)


func _exit_tree() -> void:
	_release_ambient_dialogue()
	# Libera o parceiro se este NPC for removido durante a aproximacao.
	if is_instance_valid(_chat_approach_partner):
		var partner: Customer = _chat_approach_partner
		_chat_approach_partner = null
		if partner._chat_approach_partner == self:
			partner._chat_approach_partner = null
			if partner.current_state == State.APPROACHING_CHAT:
				partner.start_wandering()


# =========================================================
# PROCESSAMENTO DOS ESTADOS
# =========================================================
func _physics_process(delta: float) -> void:
	# NPCs parados continuam registrados na evasao como obstaculos.
	if current_state not in [
		State.ENTERING, State.GOING_TO_SERVICE, State.WANDERING,
		State.APPROACHING_CHAT, State.LEAVING
	]:
		navigation_agent.velocity = Vector2.ZERO

	if chat_cooldown > 0.0:
		chat_cooldown = maxf(0.0, chat_cooldown - delta)

	match current_state:
		State.ENTERING, State.GOING_TO_SERVICE:
			if global_position.distance_to(service_position) <= 12.0:
				arrive_at_service()
			else:
				move_towards_position(service_position)

		State.WANDERING:
			if not is_ambient:
				current_state = State.GOING_TO_SERVICE
				return
			if chat_cooldown <= 0.0 and try_find_chat_partner():
				return
			move_towards_position(wander_target)
			wander_timeout -= delta
			if global_position.distance_to(wander_target) <= 4.0 or wander_timeout <= 0.0:
				start_socializing()

		State.SOCIALIZING:
			if chat_cooldown <= 0.0 and try_find_chat_partner():
				return
			velocity = Vector2.ZERO
			play_animation(&"idle")
			socialize_timer -= delta
			if socialize_timer <= 0.0:
				if wanders_left > 0:
					start_wandering()
				else:
					clear_dialogue_bubble()
					if is_ambient:
						wanders_left = randi_range(2, 5)
						start_wandering()
					else:
						current_state = State.GOING_TO_SERVICE

		State.APPROACHING_CHAT:
			_process_chat_approach(delta)

		State.CHATTING:
			velocity = Vector2.ZERO
			play_animation(&"idle")
			chat_timer -= delta
			if chat_timer <= 0.0 or not is_instance_valid(chat_partner):
				chat_partner = null
				_release_ambient_dialogue()
				clear_dialogue_bubble()
				chat_cooldown = randf_range(5.0, 10.0)
				if wanders_left > 0:
					start_wandering()
				else:
					if is_ambient:
						wanders_left = randi_range(2, 5)
						start_wandering()
					else:
						current_state = State.GOING_TO_SERVICE

		State.WAITING_FOR_ORDER:
			velocity = Vector2.ZERO
			play_animation(&"idle")

		State.THANKING:
			velocity = Vector2.ZERO

		State.LEAVING:
			move_towards_position(exit_position)
			if global_position.distance_to(exit_position) <= 12.0:
				customer_exited.emit()
				queue_free()

		State.INACTIVE:
			velocity = Vector2.ZERO


# =========================================================
# ROTA DO CLIENTE
# =========================================================
func start_customer_route(entry: Vector2, service: Vector2, exit: Vector2) -> void:
	global_position = entry
	_navigation_target_set = false
	service_position = service
	exit_position = exit
	completed = false
	last_delivery_had_spoiled_food = false
	last_delivery_had_wrong_items = false
	last_spoiled_foods.clear()
	requested_items.clear()
	last_missing_items.clear()
	order_label.visible = false
	message_label.visible = false
	message_label.text = ""
	speech_bubble.hide_bubble()
	interaction_collision.set_deferred("disabled", true)
	wanders_left = 0
	current_state = State.ENTERING
	chat_partner = null
	chat_timer = 0.0
	_chat_approach_partner = null
	_chat_approach_timer = 0.0
	velocity = Vector2.ZERO
	play_animation(&"walk_right")


# =========================================================
# PASSEIO E SOCIALIZACAO
# =========================================================
func pick_random_wander_target() -> void:
	var center_pos: Vector2 = initial_spawn_position if is_ambient else service_position
	var random_x: float = randf_range(-wander_radius, wander_radius)
	var random_y: float = randf_range(-wander_radius, wander_radius)
	wander_target = center_pos + Vector2(random_x, random_y)
	wander_timeout = randf_range(3.0, 5.0)


func start_socializing() -> void:
	current_state = State.SOCIALIZING
	socialize_timer = randf_range(2.0, 4.0)
	var frases: Array[String] = [
		"Que dia bonito!", "Vou dar uma olhada ali...", "Olá!",
		"As frutas parecem ótimas hoje.", "..."
	]
	var manager: Node = _ambient_manager()
	if manager != null:
		manager.request_dialogue(self, frases.pick_random())


func start_wandering() -> void:
	_release_ambient_dialogue()
	clear_dialogue_bubble()
	_chat_approach_partner = null
	_chat_approach_timer = 0.0
	_navigation_target_set = false
	wanders_left -= 1
	current_state = State.WANDERING
	pick_random_wander_target()


# =========================================================
# NAVEGACAO
# =========================================================
func move_towards_position(target: Vector2) -> void:
	var nav_map: RID = navigation_agent.get_navigation_map()
	if NavigationServer2D.map_get_iteration_id(nav_map) == 0:
		velocity = Vector2.ZERO
		navigation_agent.velocity = Vector2.ZERO
		return

	if not _navigation_target_set or _navigation_target.distance_squared_to(target) > 1.0:
		_navigation_target_set = true
		_navigation_target = target
		navigation_agent.target_position = target

	if navigation_agent.is_navigation_finished():
		velocity = Vector2.ZERO
		navigation_agent.velocity = Vector2.ZERO
		play_animation(&"idle")
		return

	var next_point: Vector2 = navigation_agent.get_next_path_position()
	var direction: Vector2 = global_position.direction_to(next_point)
	if absf(direction.x) > 0.01:
		client_sprite.flip_h = direction.x < 0.0
	play_animation(&"walk_right")
	navigation_agent.velocity = direction * speed


func _on_navigation_velocity_computed(safe_velocity: Vector2) -> void:
	if current_state not in [
		State.ENTERING, State.GOING_TO_SERVICE, State.WANDERING,
		State.APPROACHING_CHAT, State.LEAVING
	]:
		velocity = Vector2.ZERO
		return
	velocity = safe_velocity
	if velocity.length_squared() > 1.0:
		move_and_slide()
	else:
		play_animation(&"idle")


# =========================================================
# APROXIMACAO INTELIGENTE PARA CONVERSA
# =========================================================
func try_find_chat_partner() -> bool:
	if not is_ambient:
		return false
	var manager: Node = _ambient_manager()
	if manager != null and manager._has_active_order():
		return false

	var others: Array[Node] = get_tree().get_nodes_in_group("customers")
	for other_node in others:
		if other_node == self or not (other_node is Customer):
			continue
		var other: Customer = other_node as Customer
		if not other.is_ambient:
			continue
		if other.current_state not in [State.WANDERING, State.SOCIALIZING]:
			continue
		if other.chat_cooldown > 0.0:
			continue
		if is_instance_valid(other._chat_approach_partner):
			continue
		if global_position.distance_to(other.global_position) > chat_detection_radius:
			continue
		_start_chat_approach(other)
		return true
	return false


func _start_chat_approach(partner: Customer) -> void:
	if not is_instance_valid(partner) or not is_ambient or not partner.is_ambient:
		return
	if is_instance_valid(_chat_approach_partner) or is_instance_valid(partner._chat_approach_partner):
		return

	var direction: Vector2 = global_position.direction_to(partner.global_position)
	if direction.length_squared() < 0.001:
		direction = Vector2.RIGHT
	var perpendicular: Vector2 = Vector2(-direction.y, direction.x)
	var midpoint: Vector2 = (global_position + partner.global_position) * 0.5
	var side_offset: float = 22.0

	_chat_approach_partner = partner
	partner._chat_approach_partner = self
	_chat_approach_target = midpoint - perpendicular * side_offset
	partner._chat_approach_target = midpoint + perpendicular * side_offset
	_chat_approach_timer = chat_approach_timeout
	partner._chat_approach_timer = chat_approach_timeout
	current_state = State.APPROACHING_CHAT
	partner.current_state = State.APPROACHING_CHAT
	_navigation_target_set = false
	partner._navigation_target_set = false
	velocity = Vector2.ZERO
	partner.velocity = Vector2.ZERO
	clear_dialogue_bubble()
	partner.clear_dialogue_bubble()


func _process_chat_approach(delta: float) -> void:
	if not is_ambient or not is_instance_valid(_chat_approach_partner):
		_cancel_chat_approach()
		return
	var partner: Customer = _chat_approach_partner
	if not partner.is_inside_tree() or not partner.is_ambient:
		_cancel_chat_approach()
		return
	var manager: Node = _ambient_manager()
	if manager != null and manager._has_active_order():
		_cancel_chat_approach()
		return

	_chat_approach_timer -= delta
	if global_position.distance_to(partner.global_position) <= chat_start_distance:
		_begin_ambient_chat(partner)
		return
	if _chat_approach_timer <= 0.0:
		_cancel_chat_approach()
		return
	move_towards_position(_chat_approach_target)


func _begin_ambient_chat(partner: Customer) -> void:
	if not is_instance_valid(partner):
		_cancel_chat_approach()
		return
	var shared_time: float = randf_range(3.0, 5.0)
	_chat_approach_partner = null
	partner._chat_approach_partner = null
	_chat_approach_timer = 0.0
	partner._chat_approach_timer = 0.0
	_navigation_target_set = false
	partner._navigation_target_set = false
	# Primeiro coloca os dois NPCs no estado de conversa.
	# O balão global só é solicitado depois, evitando que o segundo
	# NPC encerre o diálogo iniciado pelo primeiro.
	_pending_chat_line = ""
	start_chat_with(partner, true, shared_time)
	partner.start_chat_with(self, false, shared_time)

	var manager: Node = _ambient_manager()
	if manager != null and not _pending_chat_line.is_empty():
		manager.request_dialogue(self, _pending_chat_line)
	_pending_chat_line = ""


func _cancel_chat_approach() -> void:
	var partner: Customer = _chat_approach_partner
	_chat_approach_partner = null
	_chat_approach_timer = 0.0
	_navigation_target_set = false
	velocity = Vector2.ZERO
	if current_state == State.APPROACHING_CHAT:
		start_wandering()
	if is_instance_valid(partner) and partner._chat_approach_partner == self:
		partner._chat_approach_partner = null
		partner._chat_approach_timer = 0.0
		partner._navigation_target_set = false
		partner.velocity = Vector2.ZERO
		if partner.current_state == State.APPROACHING_CHAT:
			partner.start_wandering()


# =========================================================
# ATENDIMENTO E PEDIDOS
# =========================================================
func arrive_at_service() -> void:
	global_position = service_position
	velocity = Vector2.ZERO
	current_state = State.WAITING_FOR_ORDER
	interaction_collision.set_deferred("disabled", false)
	play_animation(&"idle")
	reached_service.emit()


func set_order(new_order: Array[String]) -> void:
	requested_items = new_order.duplicate()
	completed = false
	last_delivery_had_spoiled_food = false
	last_delivery_had_wrong_items = false
	last_spoiled_foods.clear()
	last_missing_items.clear()
	update_order_label()
	order_label.visible = false
	show_order_bubble()


func update_order_label() -> void:
	if requested_items.is_empty():
		order_label.text = "Aguardando pedido..."
		return
	order_label.text = "Pedido: " + " + ".join(requested_items)


# =========================================================
# ENTREGA
# =========================================================
func interact(player: Player) -> void:
	if current_state != State.WAITING_FOR_ORDER:
		return
	if completed:
		show_message("Pedido já entregue!")
		return
	if requested_items.is_empty():
		show_message("Ainda não tenho um pedido.")
		return
	if player == null:
		return

	var selected_items: Array[FoodData] = player.get_selected_inventory_items()
	if selected_items.is_empty():
		show_message("Selecione os alimentos na mochila primeiro.")
		return
	if selected_items.size() != requested_items.size():
		show_message("Selecione exatamente %d alimento(s)." % requested_items.size())
		return

	var missing_items: Array[String] = get_missing_items_from_selection(selected_items)
	last_delivery_had_wrong_items = not missing_items.is_empty()
	last_missing_items = missing_items.duplicate()
	var delivered_items: Array[FoodData] = []
	delivered_items.append_array(selected_items)
	check_spoiled_foods(delivered_items)
	player.remove_food_items(delivered_items)
	completed = true
	interaction_collision.set_deferred("disabled", true)
	order_completed.emit()

	if last_delivery_had_wrong_items or last_delivery_had_spoiled_food:
		order_label.text = "Pedido incorreto!"
		if last_delivery_had_spoiled_food:
			show_message("Um alimento estava impróprio para consumo!")
		else:
			show_message("Os alimentos não correspondem ao pedido!")
		await failed_delivery_and_leave()
	else:
		order_label.text = "Pedido entregue!"
		show_message("Muito obrigado!")
		await thank_and_leave()


func get_missing_items_from_selection(selected_items: Array[FoodData]) -> Array[String]:
	var selected_names: Array[String] = []
	for food in selected_items:
		if food == null:
			continue
		selected_names.append(food.item_name)
	var available_names: Array[String] = []
	available_names.append_array(selected_names)
	var missing_items: Array[String] = []
	for required_name in requested_items:
		if required_name in available_names:
			available_names.erase(required_name)
		else:
			missing_items.append(required_name)
	return missing_items


# =========================================================
# ALIMENTOS DETERIORADOS
# =========================================================
func check_spoiled_foods(delivered_items: Array[FoodData]) -> void:
	last_delivery_had_spoiled_food = false
	last_spoiled_foods.clear()
	for food in delivered_items:
		if food == null:
			continue
		if food.is_spoiled:
			last_delivery_had_spoiled_food = true
			last_spoiled_foods.append(food)


func get_last_spoiled_food_names() -> Array[String]:
	var spoiled_names: Array[String] = []
	for food in last_spoiled_foods:
		if food == null:
			continue
		if food.item_name not in spoiled_names:
			spoiled_names.append(food.item_name)
	return spoiled_names


# =========================================================
# ANIMACOES DE ENTREGA
# =========================================================
func thank_and_leave() -> void:
	current_state = State.THANKING
	velocity = Vector2.ZERO

	if client_sprite.sprite_frames != null and client_sprite.sprite_frames.has_animation(&"thank"):
		client_sprite.play(&"thank")
	else:
		play_animation(&"idle")

	# Tempo suficiente para a criança ler e observar.
	await get_tree().create_timer(THANK_FEEDBACK_DURATION).timeout

	if not is_inside_tree():
		return

	order_label.visible = false
	message_version += 1
	clear_dialogue_bubble()
	current_state = State.LEAVING
	play_animation(&"walk_right")


func failed_delivery_and_leave() -> void:
	current_state = State.THANKING
	velocity = Vector2.ZERO

	if client_sprite.sprite_frames != null and client_sprite.sprite_frames.has_animation(&"sad"):
		client_sprite.play(&"sad")
	else:
		play_animation(&"idle")

	# Erros precisam de ainda mais tempo para compreensão.
	await get_tree().create_timer(ERROR_FEEDBACK_DURATION).timeout

	if not is_inside_tree():
		return

	order_label.visible = false
	message_version += 1
	clear_dialogue_bubble()
	current_state = State.LEAVING
	play_animation(&"walk_right")


# =========================================================
# VARIACAO VISUAL
# =========================================================
func select_random_client() -> void:
	if client_variations.is_empty():
		return
	var selected_frames: SpriteFrames = client_variations.pick_random() as SpriteFrames
	if selected_frames != null:
		client_sprite.sprite_frames = selected_frames


func play_animation(animation_name: StringName) -> void:
	if client_sprite.sprite_frames == null:
		return
	if not client_sprite.sprite_frames.has_animation(animation_name):
		return
	if client_sprite.animation != animation_name:
		client_sprite.play(animation_name)


# =========================================================
# MENSAGENS E BALOES
# =========================================================
func show_message(message: String) -> void:
	message_version += 1
	var version: int = message_version

	show_dialogue_bubble(message)

	await get_tree().create_timer(NORMAL_MESSAGE_DURATION).timeout

	if not is_inside_tree() or version != message_version:
		return

	# Durante o agradecimento ou erro, quem controla
	# a duração da mensagem é a função de feedback.
	if current_state == State.THANKING:
		return

	clear_dialogue_bubble()

	if current_state == State.WAITING_FOR_ORDER and not completed:
		show_order_bubble()


func show_dialogue_bubble(message: String) -> void:
	if message.is_empty():
		clear_dialogue_bubble()
		return
	message_label.text = message
	message_label.visible = false
	speech_bubble.show_dialogue(message)


func clear_dialogue_bubble() -> void:
	message_label.text = ""
	message_label.visible = false
	if is_instance_valid(speech_bubble):
		speech_bubble.hide_bubble()


func show_order_bubble() -> void:
	if requested_items.is_empty():
		speech_bubble.hide_bubble()
		return
	var icons: Array[Texture2D] = []
	for requested_name: String in requested_items:
		var icon: Texture2D = find_food_icon(requested_name)
		if icon == null:
			speech_bubble.show_dialogue(" + ".join(requested_items))
			return
		icons.append(icon)
	speech_bubble.show_order(icons)


func find_food_icon(food_name: String) -> Texture2D:
	for food: FoodData in food_catalog:
		if food == null:
			continue
		if food.item_name.strip_edges().to_lower() == food_name.strip_edges().to_lower():
			return food.icon
	return null


# =========================================================
# INTERACAO ENTRE NPCs
# =========================================================
func start_chat_with(partner: Customer, is_initiator: bool, time: float) -> void:
	if not is_instance_valid(partner):
		return
	_release_ambient_dialogue()
	clear_dialogue_bubble()
	current_state = State.CHATTING
	chat_partner = partner
	chat_timer = time
	velocity = Vector2.ZERO
	play_animation(&"idle")
	client_sprite.flip_h = partner.global_position.x < global_position.x

	if is_initiator:
		var dialogs: Array = [
			["Bom dia!", "Olá!"],
			["Que calor, né?", "Nem me fale!"],
			["As frutas estão ótimas.", "Vou levar algumas."],
			["Viu o Sauim por aí?", "Acho que sim!"],
			["A feira tá cheia hoje.", "Sempre aos finais de semana!"],
			["Hummm... cheiro bom!", "É da barraca de proteínas!"]
		]
		var chosen_dialog: Array = dialogs.pick_random()
		# Guarda a fala. O balão será solicitado em _begin_ambient_chat()
		# somente depois que os dois NPCs estiverem em CHATTING.
		_pending_chat_line = str(chosen_dialog[0])
