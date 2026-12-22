
class_name CustomerManager
extends Node2D

signal customer_spawned(customer: Customer)
signal customer_reached_service(customer: Customer)
signal customer_order_completed(customer: Customer)
signal customer_left(customer: Customer)


# =========================================================
# CONFIGURAÇÕES
# =========================================================

@export_category("Clientes")

@export var customer_scene: PackedScene

@export_range(0.0, 15.0, 0.5)
var next_customer_delay: float = 3.0

@export var start_automatically: bool = true

# Manter em 1 até atualizar o main.gd.
@export_range(1, 3, 1)
var max_active_customers: int = 1


# =========================================================
# REFERÊNCIAS
# =========================================================

@onready var entry_point: Marker2D = \
	$CustomerRoute/EntryPoint

@onready var exit_point: Marker2D = \
	$CustomerRoute/ExitPoint

@onready var service_points: Array[Marker2D] = [
	$CustomerRoute/ServicePoints/ServicePoint1,
	$CustomerRoute/ServicePoints/ServicePoint2,
	$CustomerRoute/ServicePoints/ServicePoint3
]


# =========================================================
# ESTADO
# =========================================================

var active_customers: Array[Customer] = []

# Marker2D -> Customer
var occupied_service_points: Dictionary = {}

# Customer -> Marker2D
var customer_service_points: Dictionary = {}

var spawning_enabled: bool = true
var spawn_request_version: int = 0
var spawn_scheduled: bool = false


# =========================================================
# INICIALIZAÇÃO
# =========================================================

func _ready() -> void:
	spawning_enabled = start_automatically

	if spawning_enabled:
		call_deferred("spawn_customer")


# =========================================================
# PONTOS DE ATENDIMENTO
# =========================================================

func get_available_service_point() -> Marker2D:
	for point in service_points:
		if not is_instance_valid(point):
			continue

		if not occupied_service_points.has(point):
			return point

	return null


func reserve_service_point(
	point: Marker2D,
	customer: Customer
) -> bool:
	if not is_instance_valid(point):
		return false

	if not is_instance_valid(customer):
		return false

	if occupied_service_points.has(point):
		return false

	occupied_service_points[point] = customer
	customer_service_points[customer] = point

	return true


func release_customer_service_point(
	customer: Customer
) -> void:
	if not customer_service_points.has(customer):
		return

	var point: Marker2D = customer_service_points[customer]

	customer_service_points.erase(customer)
	occupied_service_points.erase(point)


# =========================================================
# CRIAÇÃO DE CLIENTES
# =========================================================

func spawn_customer() -> void:
	if not spawning_enabled:
		return

	if active_customers.size() >= max_active_customers:
		return

	if customer_scene == null:
		push_error("Customer Scene não configurada.")
		return

	var point: Marker2D = get_available_service_point()

	if point == null:
		return

	var instance: Node = customer_scene.instantiate()

	if not instance is Customer:
		push_error("A cena instanciada não possui Customer.")
		instance.free()
		return

	var customer: Customer = instance as Customer

	add_child(customer)

	if not reserve_service_point(point, customer):
		customer.queue_free()
		return

	active_customers.append(customer)

	connect_customer_signals(customer)

	customer.start_customer_route(
		entry_point.global_position,
		point.global_position,
		exit_point.global_position
	)

	customer_spawned.emit(customer)

	# Se houver capacidade, agenda outra chegada.
	if active_customers.size() < max_active_customers:
		schedule_next_customer()


# =========================================================
# SINAIS
# =========================================================

func connect_customer_signals(
	customer: Customer
) -> void:
	customer.reached_service.connect(
		_on_customer_reached_service.bind(customer)
	)

	customer.order_completed.connect(
		_on_customer_order_completed.bind(customer)
	)

	customer.customer_exited.connect(
		_on_customer_exited.bind(customer)
	)


func _on_customer_reached_service(
	customer: Customer
) -> void:
	if not active_customers.has(customer):
		return

	customer_reached_service.emit(customer)


func _on_customer_order_completed(
	customer: Customer
) -> void:
	if not active_customers.has(customer):
		return

	customer_order_completed.emit(customer)


func _on_customer_exited(
	customer: Customer
) -> void:
	if not active_customers.has(customer):
		return

	release_customer_service_point(customer)

	active_customers.erase(customer)

	customer_left.emit(customer)

	schedule_next_customer()


# =========================================================
# AGENDAMENTO
# =========================================================

func schedule_next_customer() -> void:
	if not spawning_enabled:
		return

	if spawn_scheduled:
		return

	if active_customers.size() >= max_active_customers:
		return

	if get_available_service_point() == null:
		return

	spawn_scheduled = true
	spawn_request_version += 1

	var request_version: int = spawn_request_version

	await get_tree().create_timer(
		next_customer_delay
	).timeout

	if not is_inside_tree():
		return

	if request_version != spawn_request_version:
		return

	spawn_scheduled = false

	if not spawning_enabled:
		return

	spawn_customer()


# =========================================================
# CONTROLE DE CLIENTES
# =========================================================

func set_max_active_customers(amount: int) -> void:
	max_active_customers = clampi(amount, 1, 3)

	if spawning_enabled:
		schedule_next_customer()


func get_active_customer_count() -> int:
	return active_customers.size()


func get_active_customers() -> Array[Customer]:
	return active_customers.duplicate()


func stop_spawning() -> void:
	spawning_enabled = false
	spawn_request_version += 1
	spawn_scheduled = false


func start_spawning() -> void:
	if spawning_enabled:
		return

	spawning_enabled = true
	schedule_next_customer()


func remove_current_customer() -> void:
	if active_customers.is_empty():
		return

	var customer: Customer = active_customers[0]

	release_customer_service_point(customer)
	active_customers.erase(customer)

	if is_instance_valid(customer):
		customer.queue_free()

	schedule_next_customer()
