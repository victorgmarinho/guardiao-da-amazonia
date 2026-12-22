class_name FoodStall
extends StaticBody2D


# =========================================================
# IDENTIFICAÇÃO
# =========================================================

@export_category("Identificação")

@export var category_name: String = "Alimentos"


# =========================================================
# ALIMENTOS
# =========================================================

@export_category("Alimentos")

@export var available_foods: Array[FoodData] = []

@export var unfit_foods: Array[FoodData] = []


# =========================================================
# PRATELEIRA
# =========================================================

@export_category("Prateleira")


@export_range(1, 12, 1)
var units_per_food: int = 6


@export_range(1, 6, 1)
var shelf_columns: int = 3


@export_range(1, 3, 1)
var blocks_per_row: int = 2


@export_range(0, 4, 1)
var spoiled_units_per_eligible_food: int = 1


@export var shuffle_units_on_open: bool = true


# =========================================================
# PROGRESSÃO
# =========================================================

@export_category("Progressão")

@export var unfit_foods_enabled: bool = false


# =========================================================
# INTERAÇÃO
# =========================================================

func interact(
	player: Player
) -> void:
	var stall_menu: StallMenu = (
		get_tree().get_first_node_in_group(
			"stall_menu"
		) as StallMenu
	)

	if stall_menu == null:
		push_error(
			"Nenhum StallMenu foi encontrado "
			+ "no grupo 'stall_menu'."
		)
		return

	stall_menu.open_stall(
		self,
		player
	)


# =========================================================
# ALIMENTOS SAUDÁVEIS
# =========================================================

func get_healthy_foods() -> Array[FoodData]:
	var healthy_foods: Array[FoodData] = []

	for food in available_foods:
		if food == null:
			continue

		healthy_foods.append(
			food
		)

	return healthy_foods


# =========================================================
# UNIDADES DA PRATELEIRA
# =========================================================

func get_shelf_units(
	healthy_food: FoodData
) -> Array[FoodData]:
	var shelf_units: Array[FoodData] = []

	if healthy_food == null:
		return shelf_units

	var amount: int = maxi(
		units_per_food,
		1
	)

	# Cria todas saudáveis primeiro.
	for _index in range(amount):
		shelf_units.append(
			healthy_food
		)

	# Depois substitui algumas por deterioradas.
	if unfit_foods_enabled:
		var spoiled_food: FoodData = \
			find_matching_unfit_food(
				healthy_food
			)

		if spoiled_food != null:
			var spoiled_amount: int = clampi(
				spoiled_units_per_eligible_food,
				0,
				shelf_units.size()
			)

			for index in range(
				spoiled_amount
			):
				shelf_units[index] = \
					spoiled_food

	if shuffle_units_on_open:
		shelf_units.shuffle()

	return shelf_units


# =========================================================
# DETERIORADO CORRESPONDENTE
# =========================================================

func find_matching_unfit_food(
	healthy_food: FoodData
) -> FoodData:
	if healthy_food == null:
		return null

	var healthy_name: String = \
		normalize_food_name(
			healthy_food.item_name
		)

	for spoiled_food in unfit_foods:
		if spoiled_food == null:
			continue

		var spoiled_name: String = \
			normalize_food_name(
				spoiled_food.item_name
			)

		if spoiled_name == healthy_name:
			return spoiled_food

	return null


# =========================================================
# VERIFICAÇÃO DE BARRACA
# =========================================================

func accepts_food(
	food: FoodData
) -> bool:
	if food == null:
		return false

	var food_name: String = \
		normalize_food_name(
			food.item_name
		)

	for available_food in available_foods:
		if available_food == null:
			continue

		if (
			normalize_food_name(
				available_food.item_name
			) == food_name
		):
			return true

	for unfit_food in unfit_foods:
		if unfit_food == null:
			continue

		if (
			normalize_food_name(
				unfit_food.item_name
			) == food_name
		):
			return true

	return false


func normalize_food_name(
	food_name: String
) -> String:
	return (
		food_name
		.strip_edges()
		.to_lower()
	)


# =========================================================
# COMPATIBILIDADE
# =========================================================

func get_display_foods() -> Array[FoodData]:
	var foods: Array[FoodData] = []

	foods.append_array(
		get_healthy_foods()
	)

	if unfit_foods_enabled:
		for food in unfit_foods:
			if food != null:
				foods.append(food)

	return foods


# =========================================================
# PROGRESSÃO
# =========================================================

func set_unfit_foods_enabled(
	enabled: bool
) -> void:
	unfit_foods_enabled = enabled
