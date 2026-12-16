extends Node2D


# =========================================================
# ALIMENTOS DOS PEDIDOS
# =========================================================

# Grupos educativos: não são equivalentes às categorias das barracas.
# Os nomes devem coincidir com FoodData.item_name.
const CARBOIDRATOS: Array[String] = [
	"Arroz", "Batata comum", "Batata-doce", "Macaxeira", "Milho", "Tapioca"
]

const PROTEINAS: Array[String] = [
	"Carne de caça", "Frango", "Ovo", "Tambaqui", "Pacu", "Jaraqui"
]

const VITAMINAS_MINERAIS: Array[String] = [
	"Açaí", "Alface", "Banana", "Cenoura", "Cupuaçu", "Jerimum",
	"Laranja", "Mamão", "Manga", "Melancia", "Tomate"
]

# Pedidos usam apenas recursos realmente disponíveis nas barracas.
var food_catalog: Array[FoodData] = []


# =========================================================
# CONFIGURAÇÕES DA MISSÃO
# =========================================================

@export_category("Missão")

@export var target_orders: int = 26

@export var mission_time: float = 1080.0

@export var low_time_warning: float = 60.0

@export_range(0.5, 10.0, 0.1)
var feedback_duration: float = 2.5

var feedback_hide_timer: SceneTreeTimer = null
var _feedback_token: int = 0


# =========================================================
# REAÇÕES DO JOGADOR
# =========================================================

@export_category("Reações do jogador")

@export var reaction_normal: Texture2D
@export var reaction_happy: Texture2D
@export var reaction_confused: Texture2D

@export_range(0.1, 5.0, 0.1)
var reaction_duration: float = 1.5

# =========================================================
# DEBUG / TESTES
# =========================================================

@export_category("Debug")

@export var debug_mode: bool = false

@export_range(0, 25, 1)
var debug_start_completed_orders: int = 0


# =========================================================
# PONTUAÇÃO POR PEDIDO
# =========================================================

@export_category("Pontuação por pedido")

@export_range(1.0, 300.0, 1.0)
var order_base_time: float = 30.0

@export_range(0, 10000, 1)
var order_max_points: int = 100

@export_range(0, 1000, 1)
var points_lost_per_second: int = 5

@export_range(0, 10000, 1)
var order_min_points: int = 10


# =========================================================
# REFERÊNCIAS
# =========================================================

@onready var player: Player = \
	$Player

@onready var customer_manager: CustomerManager = \
	$CustomerManager

@onready var sauim: Sauim = \
	$Sauim

@onready var stall_menu: StallMenu = \
	$StallMenu


# =========================================================
# BARRACAS
# =========================================================

@onready var stall_hortalicas: Node = \
	get_node_or_null(
		"StallHortalicas"
	)

@onready var stall_graos: Node = \
	get_node_or_null(
		"StallGraos"
	)

@onready var stall_proteinas: Node = \
	get_node_or_null(
		"StallProteinas"
	)

@onready var stall_frutas: Node = \
	get_node_or_null(
		"StallFrutas"
	)


# =========================================================
# HUD
# =========================================================

@onready var inventory_label: Label = \
	$HUD/HUDRoot/InventoryLabel

@onready var timer_label: Label = \
	$HUD/HUDRoot/TimeScore/TextureRect/TimerLabel

@onready var score_label: Label = \
	$HUD/HUDRoot/TimeScore/TextureRect/ScoreLabel

@onready var order_points_label: Label = \
	$HUD/HUDRoot/OrderPointsLabel
	
@onready var mission_bar: Control = \
	$HUD/HUDRoot/MissionBar

@onready var mission_order_text: Label = \
	$HUD/HUDRoot/MissionBar/OrderText

@onready var mission_progress: ProgressBar = \
	$HUD/HUDRoot/MissionBar/MissionProgress

@onready var mission_progress_text: Label = \
	$HUD/HUDRoot/MissionBar/ProgressText
	
@onready var painel_feedback: Control = \
	$HUD/HUDRoot/PainelFeedback

@onready var player_reaction: TextureRect = \
	$HUD/HUDRoot/PlayerReactionPanel/PlayerReaction


# =========================================================
# SLOTS
# =========================================================

@onready var inventory_slot_1: Button = \
	$HUD/HUDRoot/InventorySlots/Slot1

@onready var inventory_slot_2: Button = \
	$HUD/HUDRoot/InventorySlots/Slot2

@onready var inventory_slot_3: Button = \
	$HUD/HUDRoot/InventorySlots/Slot3

var inventory_slot_buttons: Array[Button] = []


# =========================================================
# RESULTADO
# =========================================================


@onready var result_backdrop: ColorRect = \
	$HUD/HUDRoot/ResultBackdrop

@onready var result_panel: PanelContainer = \
	$HUD/HUDRoot/ResultPanel

@onready var result_title: Label = \
	$HUD/HUDRoot/ResultPanel/ResultContent/ResultTitle

@onready var result_label: Label = \
	$HUD/HUDRoot/ResultPanel/ResultContent/ResultLabel

@onready var result_message: Label = \
	$HUD/HUDRoot/ResultPanel/ResultContent/ResultMessage

@onready var restart_button: Button = \
	$HUD/HUDRoot/ResultPanel/ResultContent/RestartButton

@onready var menu_button: Button = \
	$HUD/HUDRoot/ResultPanel/ResultContent/MenuButton


# =========================================================
# ESTADO
# =========================================================

var completed_orders: int = 0

# =========================================================
# PROGRESSÃO DOS ESTÁGIOS
# =========================================================

# Estágio atual da experiência.
# Nunca diminui durante a partida.
var current_stage: int = 1

# Evita repetir os avisos de desbloqueio.
var last_stage_announced: int = 1


# =========================================================
# SAUIM — DICAS EDUCATIVAS
# =========================================================

# Exibe uma dica educativa após três pedidos corretos
# dentro do mesmo estágio.
const SAUIM_TIP_INTERVAL: int = 3

var correct_orders_since_tip: int = 0
var last_sauim_tip: String = ""


# =========================================================
# SAUIM — DICAS CONTEXTUAIS NAS BARRACAS
# =========================================================

@export_category("Sauim - Dicas nas Barracas")

@export_range(60.0, 300.0, 5.0)
var sauim_stall_tip_radius: float = 150.0

@export_range(0.5, 5.0, 0.1)
var sauim_stall_tip_delay: float = 1.5

@export_range(5.0, 90.0, 1.0)
var sauim_stall_tip_cooldown: float = 25.0

# Uma dica por barraca e por estágio, por partida.
var sauim_stall_tips_shown: Dictionary = {}
var sauim_stall_candidate: FoodStall = null
var sauim_stall_candidate_time: float = 0.0
var sauim_stall_cooldown_remaining: float = 0.0

var score: int = 0

var time_remaining: float = 0.0

var game_finished: bool = false
var mission_won: bool = false

var low_time_warning_shown: bool = false

var unfit_foods_unlocked: bool = false


# =========================================================
# PEDIDO ATUAL
# =========================================================

var order_active: bool = false

var order_elapsed_time: float = 0.0

var current_order_points: int = 0

var order_result_visible: bool = false

var last_order: Array[String] = []

# Cada cliente guarda seu próprio tempo e pontuação.
var customer_order_times: Dictionary = {}
var order_customer_focus: Customer = null

@export_category("Fluxo de clientes")
# Ative somente após validar os pedidos independentes com 1 cliente.
@export var enable_multiple_customers: bool = false
@export var randomize_customer_capacity: bool = true


var reaction_sequence: int = 0


# =========================================================
# READY
# =========================================================

func _ready() -> void:
	if debug_mode:
		completed_orders = clampi(
			debug_start_completed_orders,
			0,
			maxi(target_orders - 1, 0)
		)

	# O estágio evolui independentemente de penalidades futuras.
	current_stage = get_stage_for_progress(completed_orders)
	last_stage_announced = current_stage

	painel_feedback.hide()

	if is_instance_valid(player_reaction) and reaction_normal != null:
		player_reaction.texture = reaction_normal

	time_remaining = mission_time

	# O painel só aparece ao terminar a missão.
	result_panel.hide()
	result_backdrop.hide()
	result_backdrop.color = Color(0.0, 0.0, 0.0, 0.70)
	result_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP

	mission_progress.min_value = 0
	mission_progress.max_value = target_orders
	mission_progress.value = completed_orders
	mission_order_text.text = "Pedido: Aguardando cliente..."

	# A MissionBar tem 238 px de largura. Reservamos até
	# 220 px para o contador com a fila de clientes.
	mission_progress_text.position = Vector2(10.0, 53.0)
	mission_progress_text.size = Vector2(220.0, 26.0)
	mission_progress_text.add_theme_font_size_override("font_size", 15)

	setup_inventory_slots()

	validate_stall_references()
	build_food_catalog()
	validate_food_groups()

	player.inventory_changed.connect(update_inventory_display)
	player.inventory_selection_changed.connect(_on_inventory_selection_changed)

	# Reproduz o som somente quando a coleta da barraca for concluida.
	stall_menu.food_collected.connect(_on_food_collected_audio)

	customer_manager.customer_reached_service.connect(_on_customer_reached_service)
	customer_manager.customer_order_completed.connect(on_order_completed)
	customer_manager.customer_left.connect(_on_customer_left)

	# Botões da tela final.
	restart_button.pressed.connect(_play_result_button_click)
	menu_button.pressed.connect(_play_result_button_click)
	restart_button.pressed.connect(restart_mission)
	menu_button.pressed.connect(return_to_main_menu)

	update_inventory_display(player.get_inventory_copy())
	update_progress_display()
	update_score_display()
	update_timer_display()
	update_order_points_display()
	update_unfit_foods_progression()
	update_customer_capacity()

	# A musica e a ambientacao podem ser conectadas antes dos arquivos chegarem.
	AudioManager.play_music("gameplay_music")
	AudioManager.play_ambience("amazon_ambience")

	call_deferred("_show_sauim_intro")


# =========================================================
# AUDIO — COLETA DE ALIMENTOS
# =========================================================

func _on_food_collected_audio(_food: FoodData) -> void:
	AudioManager.play_sfx("food_pickup")


# =========================================================
# SLOTS
# =========================================================

func setup_inventory_slots() -> void:
	inventory_slot_buttons = [
		inventory_slot_1,
		inventory_slot_2,
		inventory_slot_3
	]

	for index in range(
		inventory_slot_buttons.size()
	):
		var slot: Button = \
			inventory_slot_buttons[index]

		slot.text = ""

		slot.disabled = true

		slot.focus_mode = \
			Control.FOCUS_NONE

		slot.pressed.connect(
			_on_inventory_slot_pressed.bind(
				index
			)
		)


# =========================================================
# VALIDAÇÃO
# =========================================================

func validate_stall_references() -> void:
	if stall_hortalicas == null:
		push_warning(
			"StallHortalicas não foi encontrada."
		)

	if stall_graos == null:
		push_warning(
			"StallGraos não foi encontrada."
		)

	if stall_proteinas == null:
		push_warning(
			"StallProteinas não foi encontrada."
		)

	if stall_frutas == null:
		push_warning(
			"StallFrutas não foi encontrada."
		)

func _show_feedback(is_correct: bool, duration: float = feedback_duration) -> void:
	if not is_instance_valid(painel_feedback):
		return

	_feedback_token += 1
	var current_token := _feedback_token

	painel_feedback.modulate.a = 1.0
	painel_feedback.exibir_resultado(is_correct)

	await get_tree().create_timer(duration).timeout

	if not is_inside_tree() or game_finished:
		return
	if current_token != _feedback_token:
		return
	if is_instance_valid(painel_feedback):
		painel_feedback.hide()

# =========================================================
# CATÁLOGO DE ALIMENTOS
# =========================================================

func get_active_stalls() -> Array[FoodStall]:
	var stalls: Array[FoodStall] = []
	for candidate in [stall_frutas, stall_hortalicas, stall_graos, stall_proteinas]:
		if candidate is FoodStall:
			stalls.append(candidate as FoodStall)
	return stalls


func build_food_catalog() -> void:
	food_catalog.clear()
	var seen: Dictionary = {}
	for stall in get_active_stalls():
		for food in stall.available_foods:
			if food == null:
				continue
			if food.is_spoiled:
				push_warning("Alimento impróprio cadastrado em Available Foods: " + food.item_name)
				continue
			var key: String = food.item_name.strip_edges().to_lower()
			if key.is_empty() or seen.has(key):
				continue
			seen[key] = true
			food_catalog.append(food)
	print("Catálogo de pedidos: ", food_catalog.size(), " alimentos próprios.")


func has_food_in_catalog(name: String) -> bool:
	var key: String = name.strip_edges().to_lower()
	for food in food_catalog:
		if food.item_name.strip_edges().to_lower() == key:
			return true
	return false


func get_available_group(group: Array[String]) -> Array[String]:
	var options: Array[String] = []
	for food_name in group:
		if has_food_in_catalog(food_name):
			options.append(food_name)
	return options


func validate_food_groups() -> void:
	for food_name in CARBOIDRATOS + PROTEINAS + VITAMINAS_MINERAIS:
		if not has_food_in_catalog(food_name):
			push_warning("Alimento não cadastrado em nenhuma barraca: " + food_name)



# =========================================================
# SAUIM INTRO
# =========================================================

func _show_sauim_intro() -> void:
	await get_tree().create_timer(
		0.8
	).timeout

	if game_finished:
		return

	if not is_instance_valid(
		sauim
	):
		return

	sauim.show_tip(
		"Vamos começar pelos carboidratos! "
		+ "Observe o pedido e selecione na mochila "
		+ "os alimentos que deseja entregar.",
		10.0,
		&"idle",
		Sauim.PRIORITY_TIP
	)


# =========================================================
# PROCESS
# =========================================================


func _process(delta: float) -> void:
	if game_finished:
		return

	update_mission_timer(delta)

	# Impede novas atualizações após o fim do tempo.
	if game_finished:
		return

	update_current_order_timer(delta)
	update_order_display(null)
	update_customer_focus_markers()
	update_sauim_stall_tips(delta)


func update_mission_timer(
	delta: float
) -> void:
	time_remaining = maxf(
		time_remaining - delta,
		0.0
	)

	update_timer_display()

	if (
		time_remaining <= low_time_warning
		and not low_time_warning_shown
	):
		low_time_warning_shown = true
		AudioManager.play_sfx("time_warning")

		if is_instance_valid(sauim):
			sauim.show_tip(
				"Atenção, Guardião! Restam apenas "
				+ str(
					int(
						low_time_warning
					)
				)
				+ " segundos!",
				8.0,
				&"alert",
				Sauim.PRIORITY_URGENT
			)

	if time_remaining <= 0.0:
		finish_mission(
			false
		)



func update_current_order_timer(delta: float) -> void:
	for customer in customer_order_times.keys():
		# Limpa referências inválidas sem apagar a entrega em andamento.
		if not is_instance_valid(customer):
			customer_order_times.erase(customer)
			continue

		# Ao entregar, o cronômetro individual é congelado.
		# Seu registro só é removido após computar os pontos.
		if customer.completed:
			continue

		customer_order_times[customer] = (
			float(customer_order_times[customer]) + delta
		)

	update_order_points_display()


func start_order_timer(customer: Customer) -> void:
	if not is_instance_valid(customer):
		return
	customer_order_times[customer] = 0.0
	order_customer_focus = customer
	order_result_visible = false
	update_order_points_display()


func finish_order_timer(customer: Customer, final_points: int) -> void:
	customer_order_times.erase(customer)
	order_result_visible = true
	current_order_points = maxi(final_points, 0)
	if order_customer_focus == customer:
		order_customer_focus = null
	update_order_points_display()


func clear_order_timer() -> void:
	_feedback_token += 1
	order_result_visible = false
	current_order_points = 0
	if is_instance_valid(painel_feedback):
		painel_feedback.hide()
	update_order_points_display()


func calculate_current_order_points(customer: Customer) -> int:
	var maximum: int = get_safe_order_max_points()
	var minimum: int = clampi(order_min_points, 0, maximum)
	var elapsed: float = float(customer_order_times.get(customer, 0.0))
	var delay: float = maxf(elapsed - maxf(order_base_time, 0.0), 0.0)
	var lost_points: int = int(delay * float(maxi(points_lost_per_second, 0)))
	return clampi(maximum - lost_points, minimum, maximum)


func get_safe_order_max_points() -> int:
	return maxi(
		order_max_points,
		0
	)


# =========================================================
# CLIENTES
# =========================================================


func _on_customer_reached_service(
	customer: Customer
) -> void:
	if game_finished:
		return

	if not is_instance_valid(customer):
		return

	# A chegada de um novo cliente não deve
	# interferir na seleção atual da mochila.
	#
	# Cada cliente recebe seu próprio pedido,
	# independentemente dos outros atendimentos.

	generate_new_order(
		customer
)

	# A indicação aparece somente quando este cliente
	# estiver pronto para ser atendido e dentro do alcance.
	create_customer_focus_marker(customer)


func _on_customer_left(
	_customer: Customer
) -> void:
	if game_finished:
		return


	customer_order_times.erase(_customer)
	if order_customer_focus == _customer:
		order_customer_focus = null
	if customer_order_times.is_empty():
		clear_order_timer()
	update_order_display(null)
	update_order_points_display()


# =========================================================
# GERAÇÃO DOS PEDIDOS
# =========================================================

func generate_new_order(
	customer: Customer
) -> void:
	if customer == null:
		return

	var new_order: Array[String] = []

	for _attempt in range(10):
		new_order = \
			generate_order_for_current_stage()

		if last_order.is_empty():
			break

		if not are_orders_equivalent(
			new_order,
			last_order
		):
			break

	if new_order.is_empty():
		push_error(
			"Não foi possível gerar um pedido."
		)

		return

	if new_order.has(""):
		push_error("Um grupo educativo não possui alimentos cadastrados. Pedido cancelado.")
		return

	new_order.shuffle()

	# Usa os FoodData das quatro barracas para obter os ícones reais.
	customer.food_catalog = food_catalog.duplicate()
	customer.set_order(
		new_order
	)

	last_order = \
		new_order.duplicate()

	start_order_timer(customer)
	AudioManager.play_sfx("new_order")
	update_order_display(customer)


# =========================================================
# CONTROLE DOS ESTÁGIOS
# =========================================================

func get_stage_for_progress(
	progress: int
) -> int:

	if progress >= 18:
		return 4

	if progress >= 10:
		return 3

	if progress >= 4:
		return 2

	return 1


func update_stage_progression() -> void:

	var unlocked_stage: int = \
		get_stage_for_progress(completed_orders)

	# Permite avançar, mas nunca regredir.
	current_stage = maxi(
		current_stage,
		unlocked_stage
	)


func generate_order_for_current_stage() -> Array[String]:
	var new_order: Array[String] = []

	# Estágio 1: 4 pedidos (0–3), dois carboidratos.
	if current_stage == 1:
		return get_random_foods_from_group(
			CARBOIDRATOS,
			2
		)

	# Estágio 2: 6 pedidos (4–9), carboidrato + proteína.
	if current_stage == 2:
		new_order.append(
			get_random_food_from_group(
				CARBOIDRATOS
			)
		)

		new_order.append(
			get_random_food_from_group(
				PROTEINAS
			)
		)

		return new_order

	# 11+:
	# um de cada grupo.
	new_order.append(
		get_random_food_from_group(
			CARBOIDRATOS
		)
	)

	new_order.append(
		get_random_food_from_group(
			PROTEINAS
		)
	)

	new_order.append(
		get_random_food_from_group(
			VITAMINAS_MINERAIS
		)
	)

	return new_order


func get_random_food_from_group(
	food_group: Array[String]
) -> String:
	var options: Array[String] = get_available_group(food_group)
	if options.is_empty():
		push_error("Não há alimentos disponíveis para um grupo de pedidos.")
		return ""
	return options.pick_random()


func get_random_foods_from_group(
	food_group: Array[String],
	amount: int
) -> Array[String]:
	var result: Array[String] = []

	if food_group.is_empty():
		return result

	var options: Array[String] = get_available_group(food_group)

	options.shuffle()

	var safe_amount: int = mini(
		amount,
		options.size()
	)

	for index in range(
		safe_amount
	):
		result.append(
			options[index]
		)

	return result


func are_orders_equivalent(
	first_order: Array[String],
	second_order: Array[String]
) -> bool:
	if first_order.size() != second_order.size():
		return false

	var first_copy: Array[String] = \
		first_order.duplicate()

	var second_copy: Array[String] = \
		second_order.duplicate()

	first_copy.sort()

	second_copy.sort()

	return first_copy == second_copy


# =========================================================
# ENTREGA
# =========================================================

func on_order_completed(customer: Customer) -> void:
	if game_finished:
		return

	if not is_instance_valid(customer):
		return

	if (
		customer.last_delivery_had_spoiled_food
		or customer.last_delivery_had_wrong_items
	):
		handle_incorrect_delivery(customer)
	else:
		handle_correct_delivery(customer)

	update_order_display(null)
	update_order_points_display()


func handle_correct_delivery(customer: Customer) -> void:
	var earned_points: int = calculate_current_order_points(customer)
	finish_order_timer(customer, earned_points)
	completed_orders += 1

	# Na ultima entrega, deixa apenas a vinheta de vitoria tocar.
	if completed_orders < target_orders:
		AudioManager.play_sfx("order_success")

	# Verifica se um novo estágio foi desbloqueado.
	update_stage_progression()

	score += earned_points
	_show_feedback(true)
	show_player_reaction(reaction_happy)
	animate_reaction_success()
	update_unfit_foods_progression()
	update_customer_capacity()
	update_progress_display()
	update_score_display()
	if completed_orders >= target_orders:
		finish_mission(true)
		return
	show_sauim_progression_message()



func handle_incorrect_delivery(customer: Customer) -> void:
	# Entrega incorreta não soma pontos.
	finish_order_timer(customer, 0)
	AudioManager.play_sfx("order_error")

	# Penalidade de um ponto de progresso, mínimo zero.
	completed_orders = maxi(completed_orders - 1, 0)

	_show_feedback(false)
	show_player_reaction(reaction_confused)
	animate_reaction_error()

	# O estágio desbloqueado nunca regride.
	update_unfit_foods_progression()
	update_customer_capacity()
	update_progress_display()
	update_score_display()

	# Monta orientações independentes para cada tipo de erro.
	var explanations: Array[String] = []

	if customer.last_delivery_had_wrong_items:
		if not customer.last_missing_items.is_empty():
			explanations.append(
				"Faltou: %s." % ", ".join(customer.last_missing_items)
			)
		else:
			explanations.append(
				"Os alimentos não correspondem ao pedido."
			)

	if customer.last_delivery_had_spoiled_food:
		var spoiled_names: Array[String] = \
			customer.get_last_spoiled_food_names()

		if spoiled_names.is_empty():
			explanations.append(
				"Um alimento estava impróprio para consumo."
			)
		else:
			explanations.append(
				"Impróprio: %s." % ", ".join(spoiled_names)
			)

	if explanations.is_empty():
		explanations.append("Confira os alimentos entregues.")

	var warning_text: String = " ".join(explanations)

	if customer.last_delivery_had_spoiled_food:
		warning_text += " Verifique a conservação dos alimentos."
	elif customer.last_delivery_had_wrong_items:
		warning_text += " Compare os itens com o pedido."

	warning_text += " Você perdeu 1 ponto de progresso."

	# Proteção de diagnóstico: não esconde um erro de dados.
	if current_stage < 4 and customer.last_delivery_had_spoiled_food:
		push_warning(
			"Alimento impróprio detectado antes do estágio 4!"
		)

	if is_instance_valid(sauim):
		sauim.show_tip(
			warning_text,
			8.0,
			&"alert",
			Sauim.PRIORITY_URGENT
		)


# =========================================================
# SAUIM
# =========================================================


# =========================================================
# CATÁLOGO DE DICAS EDUCATIVAS POR ESTÁGIO
# =========================================================

func get_sauim_stage_tips(stage: int) -> Array[String]:
	var tips: Array[String] = []

	match stage:
		1:
			tips = [
				"Carboidratos são uma importante fonte de energia!",
				"Arroz, milho e mandioca fornecem carboidratos.",
				"A batata-doce também é fonte de carboidratos!"
			]
		2:
			tips = [
				"As proteínas ajudam no crescimento e na reparação dos tecidos.",
				"Peixes, ovos e frango são fontes de proteínas.",
				"Uma alimentação variada combina diferentes nutrientes!"
			]
		3:
			tips = [
				"Frutas e hortaliças fornecem vitaminas e minerais.",
				"Variar os alimentos ajuda a obter diferentes nutrientes.",
				"Açaí e cupuaçu fazem parte da diversidade alimentar amazônica!"
			]
		4:
			tips = [
				"Mofo e cheiro estranho podem indicar deterioração.",
				"Nem todo alimento impróprio apresenta sinais visíveis!",
				"Na dúvida sobre a segurança de um alimento, não o consuma."
			]

	return tips


# =========================================================
# PROGRESSÃO E FREQUÊNCIA DAS DICAS EDUCATIVAS
# =========================================================

func show_sauim_progression_message() -> void:
	if game_finished or not is_instance_valid(sauim):
		return

	# A fala de desbloqueio tem prioridade e acontece uma vez.
	if current_stage > last_stage_announced:
		last_stage_announced = current_stage
		correct_orders_since_tip = 0

		if time_remaining <= low_time_warning:
			return

		match current_stage:
			2:
				sauim.show_tip(
					"Novo desafio! Agora os pedidos combinam "
					+ "carboidratos e proteínas.",
					7.0,
					&"happy",
					Sauim.PRIORITY_STAGE
				)
			3:
				sauim.show_tip(
					"Etapa 3! Agora os pedidos incluem alimentos "
					+ "ricos em vitaminas e minerais.",
					7.0,
					&"happy",
					Sauim.PRIORITY_STAGE
				)
			4:
				sauim.show_tip(
					"Atenção! Alguns alimentos podem estar "
					+ "impróprios para consumo.",
					7.0,
					&"alert",
					Sauim.PRIORITY_STAGE
				)
		return

	# Nos últimos segundos, evita disputar espaço com o aviso do tempo.
	if time_remaining <= low_time_warning:
		return

	correct_orders_since_tip += 1
	if correct_orders_since_tip < SAUIM_TIP_INTERVAL:
		return
	correct_orders_since_tip = 0

	var tips: Array[String] = get_sauim_stage_tips(current_stage)
	if tips.is_empty():
		return

	var available_tips: Array[String] = []
	for tip in tips:
		if tip != last_sauim_tip:
			available_tips.append(tip)

	if available_tips.is_empty():
		available_tips = tips.duplicate()

	var selected_tip: String = available_tips.pick_random()
	last_sauim_tip = selected_tip
	sauim.show_tip(
		selected_tip,
		7.5,
		&"happy",
		Sauim.PRIORITY_TIP
	)


# =========================================================
# SAUIM — PROXIMIDADE DAS BARRACAS
# =========================================================

func reset_sauim_stall_candidate() -> void:
	sauim_stall_candidate = null
	sauim_stall_candidate_time = 0.0


func update_sauim_stall_tips(delta: float) -> void:
	sauim_stall_cooldown_remaining = maxf(
		sauim_stall_cooldown_remaining - delta,
		0.0
	)

	if game_finished or not is_instance_valid(sauim):
		reset_sauim_stall_candidate()
		return

	# Não interfere com a escolha de alimentos nem com falas em curso.
	if stall_menu.is_open or sauim.tip_bubble.visible:
		reset_sauim_stall_candidate()
		return

	# Os alertas de fim de tempo são prioritários.
	if time_remaining <= low_time_warning:
		reset_sauim_stall_candidate()
		return

	if sauim_stall_cooldown_remaining > 0.0:
		reset_sauim_stall_candidate()
		return

	var nearest_stall: FoodStall = null
	var nearest_distance_squared: float = (
		sauim_stall_tip_radius * sauim_stall_tip_radius
	)

	for stall in get_active_stalls():
		if not is_instance_valid(stall):
			continue

		var interaction_area: Area2D = (
			stall.get_node_or_null("InteractionArea") as Area2D
		)
		var reference_position: Vector2 = stall.global_position
		if interaction_area != null:
			reference_position = interaction_area.global_position

		var distance_squared: float = \
			player.global_position.distance_squared_to(reference_position)

		if distance_squared < nearest_distance_squared:
			nearest_distance_squared = distance_squared
			nearest_stall = stall

	if nearest_stall == null:
		reset_sauim_stall_candidate()
		return

	# Chave por estágio: a mesma barraca poderá ensinar novamente
	# quando a missão avançar para um novo estágio.
	var tip_key: String = "%d:%s" % [
		current_stage,
		nearest_stall.name
	]

	if sauim_stall_tips_shown.has(tip_key):
		reset_sauim_stall_candidate()
		return

	if sauim_stall_candidate != nearest_stall:
		sauim_stall_candidate = nearest_stall
		sauim_stall_candidate_time = 0.0
		return

	sauim_stall_candidate_time += delta
	if sauim_stall_candidate_time < sauim_stall_tip_delay:
		return

	var tip_text: String = get_sauim_contextual_tip(nearest_stall)
	if tip_text.is_empty():
		reset_sauim_stall_candidate()
		return

	sauim_stall_tips_shown[tip_key] = true
	sauim_stall_cooldown_remaining = sauim_stall_tip_cooldown
	reset_sauim_stall_candidate()
	sauim.show_tip(
		tip_text,
		7.5,
		&"idle",
		Sauim.PRIORITY_TIP
	)


# =========================================================
# SAUIM — CONTEÚDO EDUCATIVO NAS BARRACAS
# =========================================================

func get_sauim_contextual_tip(stall: FoodStall) -> String:
	if stall == stall_graos:
		if current_stage >= 4:
			return (
				"Observe os grãos e raízes! Mofo e odores "
				+ "estranhos podem indicar deterioração."
			)
		return (
			"Arroz, milho e macaxeira fornecem carboidratos, "
			+ "importantes fontes de energia!"
		)

	if stall == stall_proteinas:
		if current_stage >= 4:
			return (
				"Atenção aos peixes e carnes! A conservação "
				+ "adequada ajuda a evitar doenças."
			)
		return (
			"Peixes, frango e ovos fornecem proteínas, "
			+ "importantes para o crescimento!"
		)

	if stall == stall_frutas:
		if current_stage >= 4:
			return (
				"Observe as frutas! Mofo ou cheiro estranho "
				+ "podem indicar deterioração."
			)
		return (
			"As frutas ajudam a fornecer fibras, vitaminas "
			+ "e minerais para o organismo!"
		)

	if stall == stall_hortalicas:
		if current_stage >= 4:
			return (
				"Confira as hortaliças! Mofo e alterações "
				+ "incomuns podem indicar deterioração."
			)
		return (
			"Alface, cenoura e tomate ajudam a tornar "
			+ "a alimentação mais variada!"
		)

	return ""


# =========================================================
# DETERIORADOS
# =========================================================

func update_unfit_foods_progression() -> void:
	unfit_foods_unlocked = (current_stage >= 4)

	set_stall_unfit_foods_enabled(
		stall_hortalicas,
		unfit_foods_unlocked
	)

	set_stall_unfit_foods_enabled(
		stall_graos,
		unfit_foods_unlocked
	)
	set_stall_unfit_foods_enabled(
		stall_proteinas,
		unfit_foods_unlocked
	)

	set_stall_unfit_foods_enabled(
		stall_frutas,
		unfit_foods_unlocked
	)


func set_stall_unfit_foods_enabled(
	stall: Node,
	enabled: bool
) -> void:
	if not is_instance_valid(
		stall
	):
		return

	if stall.has_method(
		"set_unfit_foods_enabled"
	):
		stall.call(
			"set_unfit_foods_enabled",
			enabled
		)


# =========================================================
# MOCHILA VISUAL
# =========================================================

func update_inventory_display(
	items: Array[FoodData]
) -> void:
	var capacity: int = \
		player.get_inventory_capacity()

	inventory_label.text = (
		"Mochila: %d/%d"
		% [
			items.size(),
			capacity
		]
	)

	for index in range(
		inventory_slot_buttons.size()
	):
		var slot: Button = \
			inventory_slot_buttons[index]

		if index < items.size():
			var food: FoodData = \
				items[index]

			if food != null:
				slot.icon = food.icon

				slot.text = ""

				slot.tooltip_text = \
					food.item_name

				slot.disabled = \
					game_finished

				continue

		clear_inventory_slot(
			slot
		)

	update_inventory_selection_visual()


func clear_inventory_slot(
	slot: Button
) -> void:
	slot.icon = null

	slot.text = ""

	slot.tooltip_text = ""

	slot.disabled = true

	slot.modulate = \
		Color.WHITE


func _on_inventory_slot_pressed(
	index: int
) -> void:
	if game_finished:
		return

	if (
		index < 0
		or index >= player.get_inventory_count()
	):
		return

	# Só toca quando o slot contém um alimento.
	AudioManager.play_sfx("ui_click", -6.0)

	player.toggle_inventory_item_selection(
		index
	)


func _on_inventory_selection_changed(
	_indices: Array[int]
) -> void:
	update_inventory_selection_visual()



# =========================================================
# VISUAL DA SELEÇÃO DA MOCHILA
# =========================================================

func update_inventory_selection_visual() -> void:
	for index in range(inventory_slot_buttons.size()):
		var slot: Button = inventory_slot_buttons[index]

		var has_item: bool = (
			index < player.get_inventory_count()
		)

		var is_selected: bool = (
			has_item
			and player.is_inventory_item_selected(index)
		)

		# Cores padrão.
		var background_color := Color("#184C65")
		var border_color := Color("#48778C")
		var border_width: int = 1

		# Apenas a borda fica dourada.
		if is_selected:
			border_color = Color("#FFE18B")
			border_width = 3

		var normal_style := create_inventory_slot_style(
			background_color,
			border_color,
			border_width
		)

		var hover_style := create_inventory_slot_style(
			Color("#235F79"),
			border_color,
			border_width
		)

		var empty_style := create_inventory_slot_style(
			Color("#173B4D"),
			Color("#34566A"),
			1
		)

		slot.add_theme_stylebox_override(
			"normal", normal_style
		)
		slot.add_theme_stylebox_override(
			"hover", hover_style
		)
		slot.add_theme_stylebox_override(
			"pressed", normal_style
		)
		slot.add_theme_stylebox_override(
			"disabled", empty_style
		)

		# Preserva as cores originais dos alimentos.
		slot.modulate = Color.WHITE


# =========================================================
# CRIAÇÃO DO ESTILO DOS SLOTS
# =========================================================

func create_inventory_slot_style(
	background_color: Color,
	border_color: Color,
	border_width: int
) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()

	style.bg_color = background_color
	style.border_color = border_color

	style.set_border_width_all(border_width)
	style.set_corner_radius_all(3)

	return style


# =========================================================
# CLIENTES — MARCADOR DE ATENDIMENTO
# =========================================================

func create_customer_focus_marker(customer: Customer) -> void:
	if not is_instance_valid(customer):
		return

	if customer.has_node("FocusMarker"):
		return

	var marker: Label = Label.new()
	marker.name = "FocusMarker"
	marker.text = "▼ ATENDER"
	marker.position = Vector2(-55.0, 45.0)
	marker.size = Vector2(110.0, 24.0)
	marker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	marker.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marker.z_index = 1
	marker.visible = false
	marker.add_theme_font_size_override("font_size", 11)
	marker.add_theme_color_override("font_color", Color("#FFE498"))
	marker.add_theme_color_override("font_outline_color", Color("#172B24"))
	marker.add_theme_constant_override("outline_size", 2)

	var pixel_font: Font = load(
		"res://fonts/PixelifySans-VariableFont_wght.ttf"
	) as Font
	if pixel_font != null:
		marker.add_theme_font_override("font", pixel_font)

	customer.add_child(marker)


func update_customer_focus_markers() -> void:
	if not is_instance_valid(player):
		return

	# Usa exatamente o alvo do botão Interagir, evitando
	# marcar um cliente diferente daquele que será atendido.
	var target: Node = player.get_closest_interactable()

	for customer: Customer in customer_manager.get_active_customers():
		if not is_instance_valid(customer):
			continue

		var marker: Label = (
			customer.get_node_or_null("FocusMarker") as Label
		)
		if marker == null:
			continue

		marker.visible = (
			target == customer
			and not customer.completed
			and customer.current_state == Customer.State.WAITING_FOR_ORDER
			and customer_order_times.has(customer)
			and not stall_menu.is_open
		)


# =========================================================
# HUD — PEDIDOS SIMULTÂNEOS
# =========================================================

func get_waiting_customer_count() -> int:
	var waiting_count: int = 0

	for candidate in customer_order_times.keys():
		if not is_instance_valid(candidate):
			continue
		if candidate.completed:
			continue
		if candidate.current_state == Customer.State.WAITING_FOR_ORDER:
			waiting_count += 1

	return waiting_count


func get_focused_customer() -> Customer:
	# Se o botão Interagir alcançar um cliente com pedido,
	# esse é exatamente o cliente exibido no HUD.
	var target: Node = player.get_closest_interactable()

	if target is Customer:
		var nearby_customer: Customer = target as Customer
		if (
			not nearby_customer.completed
			and nearby_customer.current_state == Customer.State.WAITING_FOR_ORDER
			and customer_order_times.has(nearby_customer)
		):
			return nearby_customer

	# Fora do alcance, mostra o pedido mais próximo
	# apenas como referência para o jogador.
	var nearest: Customer = null
	var shortest_distance: float = INF

	for candidate in customer_order_times.keys():
		if not is_instance_valid(candidate):
			continue
		if candidate.completed:
			continue
		if candidate.current_state != Customer.State.WAITING_FOR_ORDER:
			continue

		var distance: float = player.global_position.distance_squared_to(
			candidate.global_position
		)
		if distance < shortest_distance:
			shortest_distance = distance
			nearest = candidate

	return nearest


func update_queue_counter() -> void:
	if not is_instance_valid(mission_progress_text):
		return

	var next_text: String = "Pedidos: %d/%d | Fila: %d" % [
		completed_orders,
		target_orders,
		get_waiting_customer_count()
	]
	if mission_progress_text.text != next_text:
		mission_progress_text.text = next_text


func update_order_display(_customer: Customer) -> void:
	# Atualiza também a quantidade de clientes que aguardam.
	update_queue_counter()

	var customer: Customer = get_focused_customer()
	if customer == null:
		mission_order_text.text = "Pedido: Aguardando cliente..."
		mission_order_text.tooltip_text = ""
		return

	var target: Node = player.get_closest_interactable()
	var prefix: String = "Atender: " if target == customer else "Próximo: "
	var order_description: String = " + ".join(customer.requested_items)

	var next_text: String = prefix + order_description
	if mission_order_text.text != next_text:
		mission_order_text.text = next_text
	mission_order_text.tooltip_text = order_description


func update_progress_display() -> void:
	if is_instance_valid(mission_progress):
		mission_progress.max_value = target_orders
		mission_progress.value = completed_orders

	update_queue_counter()


func update_score_display() -> void:
	score_label.text = (
		"Pontos: "
		+ str(
			score
		)
	)


func update_timer_display() -> void:
	timer_label.text = (
		""
		+ format_time(
			time_remaining
		)
	)


func update_order_points_display() -> void:
	var customer: Customer = get_focused_customer()
	if customer != null:
		order_points_label.text = "Valor do pedido: %d pontos" % calculate_current_order_points(customer)
		return
	if order_result_visible:
		order_points_label.text = "Pontos do pedido: %d" % current_order_points
	else:
		order_points_label.text = "Valor do pedido: --"



func update_customer_capacity() -> void:

	var capacity: int = 1

	if enable_multiple_customers:

		var maximum: int = 1

		if current_stage >= 3:
			maximum = 3

		elif current_stage >= 2:
			maximum = 2

		if randomize_customer_capacity:
			capacity = randi_range(1, maximum)
		else:
			capacity = maximum

	customer_manager.set_max_active_customers(
		capacity
	)


# =========================================================
# REAÇÕES DO JOGADOR
# =========================================================

func show_player_reaction(
	reaction_texture: Texture2D
) -> void:
	if not is_instance_valid(player_reaction):
		return

	if reaction_texture == null:
		return

	reaction_sequence += 1
	var current_sequence: int = reaction_sequence

	player_reaction.texture = reaction_texture

	await get_tree().create_timer(
		reaction_duration
	).timeout

	if current_sequence != reaction_sequence:
		return

	if game_finished:
		return

	if reaction_normal != null:
		player_reaction.texture = reaction_normal



func animate_reaction_success() -> void:
	if not is_instance_valid(player_reaction):
		return

	player_reaction.pivot_offset = \
		player_reaction.size / 2.0

	player_reaction.scale = Vector2.ONE

	var tween: Tween = create_tween()

	tween.set_trans(
		Tween.TRANS_BACK
	)

	tween.set_ease(
		Tween.EASE_OUT
	)

	tween.tween_property(
		player_reaction,
		"scale",
		Vector2(1.15, 1.15),
		0.12
	)

	tween.tween_property(
		player_reaction,
		"scale",
		Vector2.ONE,
		0.15
	)


func animate_reaction_error() -> void:
	if not is_instance_valid(player_reaction):
		return

	var original_position: Vector2 = \
		player_reaction.position

	var tween: Tween = create_tween()

	tween.tween_property(
		player_reaction,
		"position",
		original_position + Vector2(4, 0),
		0.05
	)

	tween.tween_property(
		player_reaction,
		"position",
		original_position + Vector2(-4, 0),
		0.05
	)

	tween.tween_property(
		player_reaction,
		"position",
		original_position + Vector2(3, 0),
		0.05
	)

	tween.tween_property(
		player_reaction,
		"position",
		original_position + Vector2(-3, 0),
		0.05
	)

	tween.tween_property(
		player_reaction,
		"position",
		original_position,
		0.05
	)

# =========================================================
# FINAL
# =========================================================

func finish_mission(victory: bool) -> void:
	if game_finished:
		return

	game_finished = true
	mission_won = victory
	order_active = false

	# Encerra o audio da partida antes da tela de resultados.
	AudioManager.stop_music()
	AudioManager.stop_ambience()
	if victory:
		AudioManager.play_sfx("victory")
	else:
		AudioManager.play_music("defeat_music")

	# A tela de resultado tem prioridade sobre qualquer fala.
	if is_instance_valid(sauim):
		sauim.hide_tip()
	customer_order_times.clear()

	# Impede que o jogador interaja após o resultado.
	player.clear_inventory_selection()
	player.set_controls_enabled(false)
	disable_inventory_slots()
	customer_manager.stop_spawning()

	if stall_menu.is_open:
		stall_menu.close_menu(false)

	painel_feedback.hide()

	# Calcula o tempo efetivamente usado nesta partida.
	var used_time: float = maxf(mission_time - time_remaining, 0.0)

	result_label.text = (
		"Pedidos: %d/%d\n"
		+ "Pontuação: %d\n"
		+ "Tempo utilizado: %s"
	) % [
		completed_orders,
		target_orders,
		score,
		format_time(used_time)
	]

	if victory:
		menu_button.text = "Continuar"
		result_title.text = "MISSÃO CONCLUÍDA!"
		result_title.add_theme_color_override(
			"font_color",
			Color("#F5D27B")
		)

		result_label.text += "\nTempo restante: " + format_time(time_remaining)
		result_message.text = (
			"Parabéns, Guardião! Você ajudou a comunidade "
			+ "a fazer escolhas alimentares mais conscientes!"
		)
	else:
		menu_button.text = "Voltar ao menu"
		result_title.text = "TEMPO ESGOTADO!"
		result_title.add_theme_color_override(
			"font_color",
			Color("#F0A58B")
		)

		result_message.text = (
			"O tempo acabou, mas cada escolha é uma "
			+ "oportunidade de aprender. Continue tentando, Guardião!"
		)

	# O fundo deve ficar atrás do painel na árvore de nós.
	result_backdrop.show()
	result_panel.show()


func disable_inventory_slots() -> void:
	for slot: Button in inventory_slot_buttons:
		slot.disabled = true


func format_time(
	time_value: float
) -> String:
	var total_seconds: int = int(
		ceil(
			time_value
		)
	)

	var minutes: int = int(
		total_seconds / 60.0
	)

	var seconds: int = \
		total_seconds % 60

	return "%02d:%02d" % [
		minutes,
		seconds
	]


func restart_mission() -> void:
	get_tree().reload_current_scene()


# =========================================================
# VOLTAR AO MENU PRINCIPAL
# =========================================================

func return_to_main_menu() -> void:
	var destination_path: String = "res://scenes/main_menu.tscn"

	# O epílogo só aparece depois de vencer a missão.
	
	if mission_won:
		destination_path = "res://scenes/epilogue_victory.tscn"

	var error: Error = get_tree().change_scene_to_file(destination_path)
	if error != OK:
		push_error("Não foi possível abrir a cena: " + destination_path)


# Clique dos botões nas telas MISSÃO CONCLUÍDA e TEMPO ESGOTADO.
func _play_result_button_click() -> void:
	AudioManager.play_sfx("ui_click", -4.0)
