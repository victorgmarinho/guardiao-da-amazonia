class_name Customer
extends CharacterBody2D


signal reached_service
signal order_completed
signal customer_exited


enum State {
	INACTIVE,
	ENTERING,
	WANDERING,
	SOCIALIZING,
	CHATTING,
	GOING_TO_SERVICE,
	WAITING_FOR_ORDER,
	THANKING,
	LEAVING
}


# =========================================================
# CONFIGURAÇÕES
# =========================================================

@export_category("Comportamento")

@export var is_ambient: bool = false # Se verdadeiro, é um NPC de cenário

@export var wander_radius: float = 120.0 # Distância máxima do passeio

@export var requested_items: Array[String] = []

@export var speed: float = 90.0

@export var client_variations: Array[SpriteFrames] = []

# Cadastre aqui, pelo Inspector, os recursos FoodData existentes.
# O balão usa os ícones cadastrados; sem cadastro, exibe os nomes.
@export var food_catalog: Array[FoodData] = []


# =========================================================
# REFERÊNCIAS
# =========================================================

@onready var client_sprite: AnimatedSprite2D = \
	$ClientSprite

@onready var order_label: Label = \
	$OrderLabel

@onready var message_label: Label = \
	$MessageLabel

@onready var interaction_collision: CollisionShape2D = \
	$InteractionArea/CollisionShape2D

@onready var speech_bubble: SpeechBubble = $SpeechBubble


# =========================================================
# ESTADO
# =========================================================

var wander_timeout: float = 0.0 # NOVO: Controla se o NPC ficou preso

var initial_spawn_position: Vector2 # NOVO: Guarda o local de origem

var current_state: State = \
	State.INACTIVE

var service_position: Vector2

var exit_position: Vector2

var completed: bool = false

var message_version: int = 0

# -- NOVAS VARIÁVEIS PARA O PASSEIO --
var wander_target: Vector2

var wanders_left: int = 0

var socialize_timer: float = 0.0

# Resultado da última entrega.
var last_delivery_had_spoiled_food: bool = false

var last_delivery_had_wrong_items: bool = false

# Registra quais alimentos pedidos não foram entregues.
var last_missing_items: Array[String] = []

var last_spoiled_foods: Array[FoodData] = []

# -- NOVAS VARIÁVEIS PARA CONVERSA EM DUPLA --
var chat_partner: Customer = null
var chat_timer: float = 0.0
var chat_cooldown: float = 0.0 # Tempo para evitar que conversem de novo no mesmo segundo


# =========================================================
# INICIALIZAÇÃO
# =========================================================

func _ready() -> void:
	add_to_group("customers") # NOVO: Registra o NPC no grupo
	
	select_random_client()
	order_label.visible = false
	message_label.visible = false
	message_label.text = ""
	speech_bubble.hide_bubble()
	interaction_collision.disabled = true
	
	initial_spawn_position = global_position # Salva onde ele foi colocado

	if is_ambient:
		# Se for figurante, já inicia o loop de passeio
		wanders_left = randi_range(2, 5)
		start_wandering()
	else:
		play_animation(&"idle")


# =========================================================
# ESTADOS
# =========================================================

func _ambient_manager() -> Node:
	return get_node_or_null("/root/AmbientDialogueManager")


func _release_ambient_dialogue() -> void:
	var manager: Node = _ambient_manager()
	if manager != null:
		manager.finish_dialogue(self)


func _exit_tree() -> void:
	_release_ambient_dialogue()


func _physics_process(delta: float) -> void:
	# Reduz o tempo de espera para uma nova conversa
	if chat_cooldown > 0.0:
		chat_cooldown -= delta

	match current_state:
		State.ENTERING, State.GOING_TO_SERVICE:
			# Clientes ativos seguem direto ao ponto reservado.
			# Sem passeios ou conversas antes do pedido.
			if global_position.distance_to(service_position) <= 4.0:
				arrive_at_service()
			else:
				move_towards_position(service_position)

		State.WANDERING:
			# Passeios e conversas são exclusivos dos moradores ambientais.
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
			# Pode começar uma conversa mesmo se estiver parado observando
			if chat_cooldown <= 0.0 and try_find_chat_partner():
				return

			velocity = Vector2.ZERO
			play_animation(&"idle")
			
			socialize_timer -= delta
			if socialize_timer <= 0:
				if wanders_left > 0:
					start_wandering()
				else:
					clear_dialogue_bubble()
					if is_ambient:
						wanders_left = randi_range(2, 5)
						start_wandering()
					else:
						current_state = State.GOING_TO_SERVICE

		State.CHATTING:
			velocity = Vector2.ZERO
			play_animation(&"idle")
			
			chat_timer -= delta
			
			# Se o tempo acabou ou o outro NPC foi embora
			if chat_timer <= 0.0 or not is_instance_valid(chat_partner):
				chat_partner = null
				_release_ambient_dialogue()
				clear_dialogue_bubble()
				chat_cooldown = randf_range(5.0, 10.0) # Fica uns segundos sem querer papo
				
				# Volta para o que estava fazendo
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
			
			if global_position.distance_to(exit_position) <= 4.0:
				customer_exited.emit()
				queue_free()

		State.INACTIVE:
			velocity = Vector2.ZERO


# =========================================================
# ROTA
# =========================================================

func start_customer_route(
	entry: Vector2,
	service: Vector2,
	exit: Vector2
) -> void:
	global_position = entry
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

	# Cliente ativo: sem paradas aleatórias antes do atendimento.
	wanders_left = 0
	current_state = State.ENTERING
	chat_partner = null
	chat_timer = 0.0
	velocity = Vector2.ZERO
	play_animation(&"walk_right")


# =========================================================
# LÓGICA DE PASSEIO E SOCIALIZAÇÃO (NOVAS FUNÇÕES)
# =========================================================

func pick_random_wander_target() -> void:
	var center_pos: Vector2 = initial_spawn_position if is_ambient else service_position
	
	var random_x: float = randf_range(-wander_radius, wander_radius)
	var random_y: float = randf_range(-wander_radius, wander_radius)
	
	wander_target = center_pos + Vector2(random_x, random_y)
	
	# NOVO: Dá ao NPC no máximo de 3 a 5 segundos para alcançar o ponto.
	# Se a distância for muito longa ou ele bater numa barraca, o tempo vai acabar.
	wander_timeout = randf_range(3.0, 5.0)

func start_socializing() -> void:
	current_state = State.SOCIALIZING
	socialize_timer = randf_range(2.0, 4.0) # Fica parado de 2 a 4 segundos
	
	# Simula falas com outros NPCs ou pensamentos em voz alta
	var frases: Array[String] = [
		"Que dia bonito!", 
		"Vou dar uma olhada ali...", 
		"Olá!", 
		"As frutas parecem ótimas hoje.",
		"..."
	]
	var manager: Node = _ambient_manager()
	if manager != null:
		manager.request_dialogue(self, frases.pick_random())

func start_wandering() -> void:
	_release_ambient_dialogue()
	clear_dialogue_bubble()
	wanders_left -= 1
	current_state = State.WANDERING
	pick_random_wander_target()


func move_towards_position(
	target: Vector2
) -> void:
	var direction: Vector2 = \
		global_position.direction_to(
			target
		)

	velocity = \
		direction * speed

	if absf(direction.x) > 0.01:
		client_sprite.flip_h = \
			direction.x < 0.0

	play_animation(
		&"walk_right"
	)

	move_and_slide()


func arrive_at_service() -> void:
	global_position = \
		service_position

	velocity = Vector2.ZERO

	current_state = \
		State.WAITING_FOR_ORDER

	interaction_collision.set_deferred(
		"disabled",
		false
	)

	play_animation(
		&"idle"
	)

	reached_service.emit()


# =========================================================
# PEDIDO
# =========================================================

func set_order(
	new_order: Array[String]
) -> void:
	requested_items = \
		new_order.duplicate()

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
		order_label.text = \
			"Aguardando pedido..."

		return

	order_label.text = (
		"Pedido: "
		+ " + ".join(
			requested_items
		)
	)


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

	# =============================================
	# VERIFICAR ALIMENTOS SELECIONADOS
	# =============================================

	var selected_items: Array[FoodData] = \
		player.get_selected_inventory_items()

	if selected_items.is_empty():
		show_message(
            "Selecione os alimentos na mochila primeiro."
		)
		return

	# Pedido incompleto: não penaliza.
	if selected_items.size() != requested_items.size():
		show_message(
			"Selecione exatamente %d alimento(s)." %
			requested_items.size()
		)
		return

	# =============================================
	# VALIDAR OS ALIMENTOS
	# =============================================

	var missing_items: Array[String] = \
		get_missing_items_from_selection(
			selected_items
		)

	last_delivery_had_wrong_items = \
		not missing_items.is_empty()
	# Guarda os alimentos ausentes antes de limpar a mochila.
	last_missing_items = missing_items.duplicate()

	var delivered_items: Array[FoodData] = []
	delivered_items.append_array(selected_items)

	check_spoiled_foods(delivered_items)

	# =============================================
	# CONFIRMAR ENTREGA
	# =============================================

	player.remove_food_items(delivered_items)

	completed = true

	interaction_collision.set_deferred(
		"disabled",
		true
	)
	
	# A entrega é contabilizada imediatamente.
	# A animação do cliente acontece depois.
	order_completed.emit()


	# =============================================
	# RESULTADO DO ATENDIMENTO
	# =============================================

	if (
		last_delivery_had_wrong_items
		or last_delivery_had_spoiled_food
	):
		order_label.text = "Pedido incorreto!"

		if last_delivery_had_spoiled_food:
			show_message(
                "Um alimento estava impróprio para consumo!"
			)
		else:
			show_message(
                "Os alimentos não correspondem ao pedido!"
			)

		await failed_delivery_and_leave()

	else:
		order_label.text = "Pedido entregue!"

		show_message("Muito obrigado!")

		await thank_and_leave()



# =========================================================
# COMPARAÇÃO DA SELEÇÃO COM O PEDIDO
# =========================================================

func get_missing_items_from_selection(
	selected_items: Array[FoodData]
) -> Array[String]:
	var selected_names: Array[String] = []

	for food in selected_items:
		if food == null:
			continue

		selected_names.append(
			food.item_name
		)

	var available_names: Array[String] = []

	available_names.append_array(
		selected_names
	)

	var missing_items: Array[String] = []

	for required_name in requested_items:
		if required_name in available_names:
			available_names.erase(
				required_name
			)
		else:
			missing_items.append(
				required_name
			)

	return missing_items


# =========================================================
# ALIMENTOS DETERIORADOS
# =========================================================

func check_spoiled_foods(
	delivered_items: Array[FoodData]
) -> void:
	last_delivery_had_spoiled_food = false

	last_spoiled_foods.clear()

	for food in delivered_items:
		if food == null:
			continue

		if food.is_spoiled:
			last_delivery_had_spoiled_food = true

			last_spoiled_foods.append(
				food
			)


func get_last_spoiled_food_names() -> Array[String]:
	var spoiled_names: Array[String] = []

	for food in last_spoiled_foods:
		if food == null:
			continue

		if food.item_name not in spoiled_names:
			spoiled_names.append(
				food.item_name
			)

	return spoiled_names


# =========================================================
# ENTREGA CORRETA
# =========================================================

func thank_and_leave() -> void:
	current_state = \
		State.THANKING

	velocity = Vector2.ZERO

	if (
		client_sprite.sprite_frames != null
		and client_sprite.sprite_frames.has_animation(
			&"thank"
		)
	):
		client_sprite.play(
			&"thank"
		)

		var thank_is_looping: bool = \
			client_sprite.sprite_frames.get_animation_loop(
				&"thank"
			)

		if thank_is_looping:
			await get_tree().create_timer(
				1.0
			).timeout
		else:
			await client_sprite.animation_finished

	else:
		await get_tree().create_timer(
			1.0
		).timeout

	order_label.visible = false

	message_version += 1
	clear_dialogue_bubble()
	speech_bubble.hide_bubble()

	current_state = \
		State.LEAVING

	play_animation(
		&"walk_right"
	)


# =========================================================
# ENTREGA DETERIORADA
# =========================================================

func failed_delivery_and_leave() -> void:
	current_state = \
		State.THANKING

	velocity = Vector2.ZERO

	if (
		client_sprite.sprite_frames != null
		and client_sprite.sprite_frames.has_animation(
			&"sad"
		)
	):
		client_sprite.play(
			&"sad"
		)

		var sad_is_looping: bool = \
			client_sprite.sprite_frames.get_animation_loop(
				&"sad"
			)

		if sad_is_looping:
			await get_tree().create_timer(
				1.5
			).timeout
		else:
			await client_sprite.animation_finished

	else:
		play_animation(
			&"idle"
		)

		await get_tree().create_timer(
			1.5
		).timeout

	order_label.visible = false

	message_version += 1
	clear_dialogue_bubble()
	speech_bubble.hide_bubble()

	current_state = \
		State.LEAVING

	play_animation(
		&"walk_right"
	)


# =========================================================
# VARIAÇÃO VISUAL
# =========================================================

func select_random_client() -> void:
	if client_variations.is_empty():
		return

	var selected_frames: SpriteFrames = \
		client_variations.pick_random() as SpriteFrames

	if selected_frames != null:
		client_sprite.sprite_frames = \
			selected_frames


func play_animation(
	animation_name: StringName
) -> void:
	if client_sprite.sprite_frames == null:
		return

	if not client_sprite.sprite_frames.has_animation(
		animation_name
	):
		return

	if client_sprite.animation != animation_name:
		client_sprite.play(
			animation_name
		)


# =========================================================
# MENSAGENS
# =========================================================

func show_message(message: String) -> void:
	message_version += 1
	var version: int = message_version
	show_dialogue_bubble(message)

	await get_tree().create_timer(2.0).timeout
	if not is_inside_tree() or version != message_version:
		return

	clear_dialogue_bubble()
	if current_state == State.WAITING_FOR_ORDER and not completed:
		show_order_bubble()


# =========================================================
# BALÃO COMPARTILHADO: DIÁLOGOS E PEDIDOS
# =========================================================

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
			# Ainda sem recurso cadastrado: exibe os nomes no mesmo balão.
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
# INTERAÇÃO ENTRE NPCs
# =========================================================

func try_find_chat_partner() -> bool:
	# Apenas moradores ambientais conversam entre si.
	if not is_ambient:
		return false
	# Pedidos em atendimento têm prioridade sobre conversas ambientais.
	var manager: Node = _ambient_manager()
	if manager != null and manager._has_active_order():
		return false
	# Pega todos os clientes do cenário
	var others: Array[Node] = get_tree().get_nodes_in_group("customers")
	
	for other in others:
		# Ignora a si mesmo e nós que não são Customer
		if other == self or not (other is Customer):
			continue
		if not other.is_ambient:
			continue

		# Só conversa com outros moradores disponíveis.
		if other.current_state in [State.WANDERING, State.SOCIALIZING]:
			if other.chat_cooldown <= 0.0:
				# Checa a distância (45.0 é um bom valor de proximidade)
				if global_position.distance_to(other.global_position) < 45.0:
					# Define o mesmo tempo de conversa para os dois saírem juntos
					var shared_time: float = randf_range(3.0, 5.0)
					
					start_chat_with(other as Customer, true, shared_time)
					other.start_chat_with(self, false, shared_time)
					return true
	return false


func start_chat_with(partner: Customer, is_initiator: bool, time: float) -> void:
	_release_ambient_dialogue()
	clear_dialogue_bubble()
	current_state = State.CHATTING
	chat_partner = partner
	chat_timer = time
	velocity = Vector2.ZERO
	play_animation(&"idle")
	
	# Vira o rosto na direção do parceiro de conversa
	client_sprite.flip_h = partner.global_position.x < global_position.x
	
	# O iniciador escolhe o diálogo de ambos para fazer sentido!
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
		
		# Apenas um balão global. O parceiro conversa, mas não exibe outro.
		var manager: Node = _ambient_manager()
		if manager != null:
			manager.request_dialogue(self, str(chosen_dialog[0]))
