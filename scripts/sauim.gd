class_name Sauim
extends Node2D


# =========================================================
# PRIORIDADE DAS FALAS
# =========================================================

# Dicas comuns não podem interromper avisos importantes.
# Mensagens de estágio aguardam o fim de um aviso urgente.
const PRIORITY_TIP: int = 0
const PRIORITY_STAGE: int = 1
const PRIORITY_URGENT: int = 2


# =========================================================
# SEGUIMENTO
# =========================================================

@export_category("Seguimento")

@export var player_path: NodePath = ^"../Player"

@export var follow_offset: Vector2 = Vector2(
	48.0,
	-42.0
)

@export var follow_speed: float = 360.0
@export var teleport_distance: float = 350.0

@export var change_side_with_direction: bool = true


# =========================================================
# FLUTUAÇÃO
# =========================================================

@export_category("Flutuação")

@export var float_amplitude: float = 4.0
@export var float_speed: float = 3.0


# =========================================================
# DICAS
# =========================================================

@export_category("Dicas")

@export var default_tip_duration: float = 3.5


# =========================================================
# REFERÊNCIAS
# =========================================================

@onready var sprite: AnimatedSprite2D = \
	$SauimSprite

@onready var tip_layer: CanvasLayer = \
	$TipLayer

@onready var tip_bubble: PanelContainer = \
	$TipLayer/TipBubble

@onready var tip_label: Label = \
	$TipLayer/TipBubble/MarginContainer/TipLabel


# =========================================================
# ESTADO
# =========================================================

var player: CharacterBody2D = null

# 1 = lado direito; -1 = lado esquerdo.
var side_sign: float = 1.0

var reaction_locked: bool = false
var message_version: int = 0

# -1 significa que não há mensagem ativa.
var active_tip_priority: int = -1
var active_tip_duration: float = 0.0
var active_tip_reaction: StringName = &"idle"

# Mantém no máximo uma mensagem de etapa pendente.
# Avisos urgentes nunca são substituídos por dicas simples.
var pending_stage_message: Dictionary = {}

var float_time: float = 0.0
var original_sprite_position: Vector2


# =========================================================
# INICIALIZAÇÃO
# =========================================================

func _ready() -> void:
	player = get_node_or_null(
		player_path
	) as CharacterBody2D

	if player == null:
		push_error(
			"O Sauim não encontrou o Player. "
			+ "Confira o campo Player Path no Inspetor."
		)

		set_physics_process(false)
		return

	original_sprite_position = sprite.position

	tip_bubble.visible = false
	tip_layer.layer = 10

	# Posiciona imediatamente ao lado do jogador.
	global_position = get_target_position()

	play_animation(&"idle")


# =========================================================
# ATUALIZAÇÃO
# =========================================================

func _physics_process(delta: float) -> void:
	if not is_instance_valid(player):
		return

	update_side()

	var target_position: Vector2 = \
		get_target_position()

	var distance: float = global_position.distance_to(
		target_position
	)

	# Reposiciona imediatamente caso fique muito distante.
	if distance > teleport_distance:
		global_position = target_position
	else:
		global_position = global_position.move_toward(
			target_position,
			follow_speed * delta
		)

	update_facing()

	if reaction_locked:
		return

	if distance > 4.0:
		play_animation(&"move")
	else:
		play_animation(&"idle")


# =========================================================
# POSICIONAMENTO
# =========================================================

func update_side() -> void:
	if not change_side_with_direction:
		return

	# Fica atrás da direção horizontal do jogador.
	if player.velocity.x > 15.0:
		side_sign = -1.0

	elif player.velocity.x < -15.0:
		side_sign = 1.0


func get_target_position() -> Vector2:
	var offset: Vector2 = follow_offset

	offset.x = (
		absf(follow_offset.x)
		* side_sign
	)

	return player.global_position + offset


func update_facing() -> void:
	# Considera que a imagem original olha para a direita.
	# O Sauim sempre tenta olhar para o jogador.
	sprite.flip_h = (
		global_position.x
		> player.global_position.x
	)


# =========================================================
# ANIMAÇÕES
# =========================================================

func play_animation(
	animation_name: StringName,
	restart: bool = false
) -> void:
	if sprite.sprite_frames == null:
		return

	if not sprite.sprite_frames.has_animation(
		animation_name
	):
		if (
			sprite.sprite_frames.has_animation(&"idle")
			and sprite.animation != &"idle"
		):
			sprite.play(&"idle")

		return

	if restart or sprite.animation != animation_name:
		sprite.play(animation_name)


# =========================================================
# DICAS E REAÇÕES — COM PRIORIDADES
# =========================================================

func show_tip(
	text: String,
	duration: float = -1.0,
	reaction: StringName = &"idle",
	priority: int = PRIORITY_TIP
) -> void:
	# Uma fala menos importante não substitui outra mais importante.
	if tip_bubble.visible and priority < active_tip_priority:
		# Exceção: guardamos a última mudança de estágio para
		# apresentá-la quando o aviso urgente terminar.
		if priority == PRIORITY_STAGE:
			pending_stage_message = {
				"text": text,
				"duration": duration,
				"reaction": reaction
			}
		return

	# Se um aviso urgente interromper uma mensagem de estágio,
	# guardamos essa mensagem para retomá-la depois.
	if (
		tip_bubble.visible
		and active_tip_priority == PRIORITY_STAGE
		and priority > active_tip_priority
	):
		pending_stage_message = {
			"text": tip_label.text,
			"duration": active_tip_duration,
			"reaction": active_tip_reaction
		}

	# Uma nova mensagem válida cancela o encerramento da anterior.
	message_version += 1
	var current_version: int = message_version

	var final_duration: float = duration
	if final_duration <= 0.0:
		final_duration = default_tip_duration

	active_tip_priority = priority
	active_tip_duration = final_duration
	active_tip_reaction = reaction
	tip_label.text = text
	tip_bubble.reset_size()
	tip_bubble.visible = true

	# Preserva o reajuste dinâmico do balão.
	tip_bubble.call_deferred("reset_size")

	reaction_locked = true
	play_animation(reaction, true)

	await get_tree().create_timer(final_duration).timeout

	# Evita que timers antigos apaguem mensagens recentes.
	if current_version != message_version:
		return

	tip_bubble.visible = false
	reaction_locked = false
	active_tip_priority = -1
	play_animation(&"idle")

	# Se um novo estágio foi anunciado durante um erro,
	# exibe essa notícia somente depois do aviso urgente.
	if not pending_stage_message.is_empty():
		var stage_message: Dictionary = pending_stage_message.duplicate()
		pending_stage_message.clear()
		show_tip(
			String(stage_message.get("text", "")),
			float(stage_message.get("duration", default_tip_duration)),
			StringName(stage_message.get("reaction", &"happy")),
			PRIORITY_STAGE
		)


func hide_tip() -> void:
	# Cancela timers antigos e qualquer mensagem pendente.
	message_version += 1
	pending_stage_message.clear()
	active_tip_priority = -1

	tip_bubble.visible = false
	reaction_locked = false

	play_animation(&"idle")
