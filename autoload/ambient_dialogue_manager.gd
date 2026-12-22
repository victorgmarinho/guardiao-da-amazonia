extends Node
## AutoLoad: AmbientDialogueManager
## Apenas uma fala ambiental por vez; pedidos e feedback têm prioridade.

@export_range(1.0, 60.0, 0.5) var min_interval: float = 8.0
@export_range(1.0, 60.0, 0.5) var max_interval: float = 12.0
@export_range(0.5, 10.0, 0.5) var dialogue_duration: float = 3.0

var active_speaker: Customer = null
var remaining_duration: float = 0.0
var cooldown: float = 0.0

func _ready() -> void:
	_schedule_next()

func _process(delta: float) -> void:
	if is_instance_valid(active_speaker):
		if _has_active_order():
			finish_dialogue(active_speaker)
			return
		remaining_duration -= delta
		if remaining_duration <= 0.0:
			finish_dialogue(active_speaker)
	else:
		active_speaker = null
		cooldown = maxf(0.0, cooldown - delta)

func _has_active_order() -> bool:
	for node in get_tree().get_nodes_in_group("customers"):
		if not node is Customer:
			continue
		var customer: Customer = node as Customer
		if customer.current_state == Customer.State.WAITING_FOR_ORDER and not customer.completed and not customer.requested_items.is_empty():
			return true
	return false

func request_dialogue(speaker: Customer, phrase: String) -> bool:
	if not is_instance_valid(speaker) or phrase.is_empty():
		return false

	if is_instance_valid(active_speaker):
		return false

	if _has_active_order():
		return false

	# Conversas em dupla ignoram o cooldown.
	if speaker.current_state == Customer.State.SOCIALIZING:
		if cooldown > 0.0:
			return false
	elif speaker.current_state != Customer.State.CHATTING:
		return false

	active_speaker = speaker
	remaining_duration = dialogue_duration
	speaker.show_dialogue_bubble(phrase)

	return true

func finish_dialogue(speaker: Customer) -> void:
	if active_speaker != speaker:
		return
	if is_instance_valid(active_speaker) and is_instance_valid(active_speaker.speech_bubble):
		active_speaker.clear_dialogue_bubble()
	active_speaker = null
	remaining_duration = 0.0
	_schedule_next()

func _schedule_next() -> void:
	cooldown = randf_range(minf(min_interval, max_interval), maxf(min_interval, max_interval))
