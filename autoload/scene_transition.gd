
extends CanvasLayer

@onready var fade_rect: ColorRect = $FadeRect

const FADE_OUT_DURATION: float = 0.6
const FADE_IN_DURATION: float = 0.8

var transitioning: bool = false


func _ready() -> void:
	fade_rect.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	fade_rect.color = Color.BLACK
	fade_rect.modulate.a = 0.0
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE


func transition_to_scene(
	scene: PackedScene
) -> void:

	if transitioning or scene == null:
		return

	transitioning = true
	fade_rect.mouse_filter = Control.MOUSE_FILTER_STOP

	# Escurecer a cena atual
	var fade_out := create_tween()
	fade_out.tween_property(
		fade_rect,
		"modulate:a",
		1.0,
		FADE_OUT_DURATION
	).set_trans(Tween.TRANS_SINE)

	await fade_out.finished

	# Trocar de cena enquanto a tela está preta
	var error := get_tree().change_scene_to_packed(scene)

	if error != OK:
		push_error("Erro ao trocar de cena.")
		await _fade_in()
		transitioning = false
		return

	# Esperar a nova cena entrar na árvore
	await get_tree().process_frame

	# Revelar o jogo
	await _fade_in()

	transitioning = false


func _fade_in() -> void:
	var fade_in := create_tween()

	fade_in.tween_property(
		fade_rect,
		"modulate:a",
		0.0,
		FADE_IN_DURATION
	).set_trans(Tween.TRANS_SINE)

	await fade_in.finished

	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
