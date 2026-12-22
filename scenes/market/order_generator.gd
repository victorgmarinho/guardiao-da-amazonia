extends RefCounted
## Sorteia os itens de um candidato usando o catálogo de alimentos da missão.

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


static func create_candidate(stage: int, food_catalog: Array[FoodData]) -> Array[String]:
	if stage == 1:
		var options := _available_food_names(CARBOIDRATOS, food_catalog)
		options.shuffle()
		options.resize(mini(2, options.size()))
		return options

	var order: Array[String] = []
	order.append(_pick_food(CARBOIDRATOS, food_catalog))
	order.append(_pick_food(PROTEINAS, food_catalog))
	if stage != 2:
		order.append(_pick_food(VITAMINAS_MINERAIS, food_catalog))
	return order


static func validate_food_groups(food_catalog: Array[FoodData]) -> void:
	for food_name in CARBOIDRATOS + PROTEINAS + VITAMINAS_MINERAIS:
		if not _has_food(food_name, food_catalog):
			push_warning("Alimento não cadastrado em nenhuma barraca: " + food_name)


static func _pick_food(group: Array[String], food_catalog: Array[FoodData]) -> String:
	var options := _available_food_names(group, food_catalog)
	if options.is_empty():
		push_error("Não há alimentos disponíveis para um grupo de pedidos.")
		return ""
	return options.pick_random()


static func _available_food_names(
	group: Array[String], food_catalog: Array[FoodData]
) -> Array[String]:
	var options: Array[String] = []
	for food_name in group:
		if _has_food(food_name, food_catalog):
			options.append(food_name)
	return options


static func _has_food(name: String, food_catalog: Array[FoodData]) -> bool:
	var key := name.strip_edges().to_lower()
	for food in food_catalog:
		if food.item_name.strip_edges().to_lower() == key:
			return true
	return false
