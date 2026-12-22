extends Control

# =========================================================
# CONFIGURAÇÕES
# =========================================================

const GAME_SCENE_PATH := "res://scenes/market/main.tscn"
const PROLOGUE_SCENE_PATH := "res://scenes/ui/story/story_screen.tscn"
const SETTINGS_SAVE_PATH := "user://settings.cfg"

const PANEL_ANIMATION_DURATION := 0.30 # Somente Configurações
const PANEL_SLIDE_DISTANCE := 20.0
const MENU_FADE_DURATION := 0.25
const LOADING_FADE_DURATION := 0.30
const MIN_LOADING_TIME := 8.0
const LOADING_FINISH_DELAY := 0.4
const LOADING_TIP_INTERVAL := 2.5

const LOGO_FLOAT_DISTANCE := 6.0
const LOGO_FLOAT_DURATION := 1.4
const LOGO_INTRO_DURATION := 0.6
const LOGO_GLOW_DURATION := 1.2

const MENU_LOGO_FLOAT_DISTANCE := 5.0
const MENU_LOGO_FLOAT_DURATION := 1.6
const MENU_LOGO_INTRO_DURATION := 0.6
const MENU_LOGO_GLOW_DURATION := 1.8

# Animações dos botões do menu
const BUTTON_INTRO_DURATION := 0.38
const BUTTON_INTRO_DELAY := 0.13
const BUTTON_HOVER_SCALE := Vector2(1.05, 1.05)
const BUTTON_PRESSED_SCALE := Vector2(0.96, 0.96)
const BUTTON_ANIMATION_DURATION := 0.12

const DEFAULT_MUSIC_VOLUME := 70.0
const DEFAULT_SFX_VOLUME := 85.0

const LOADING_TIPS: Array[String] = [
	"A Amazônia possui uma das maiores biodiversidades do planeta.",
	"Evitar o desperdício de alimentos ajuda a preservar recursos naturais.",
	"O açaí é um alimento tradicional da região amazônica.",
	"Os rios amazônicos são fundamentais para a vida das comunidades locais.",
	"Separar resíduos corretamente contribui para a preservação ambiental.",
	"O cupuaçu é um fruto nativo da Amazônia.",
	"Consumir alimentos próprios para consumo protege a nossa saúde.",
	"A preservação das florestas ajuda a manter o equilíbrio climático."
]

# =========================================================
# NÓS - MENU E PAINÉIS
# =========================================================

@onready var logo_container: CenterContainer = $LogoContainer
@onready var menu_container: VBoxContainer = $MenuContainer
@onready var menu_logo: TextureRect = $LogoContainer/LogoHolder/Logo
@onready var start_button: Button = $MenuContainer/StartButton
@onready var settings_button: Button = $MenuContainer/SettingsButton
@onready var credits_button: Button = $MenuContainer/CreditsButton

@onready var credits_panel: Control = $CreditsPanel
@onready var credits_back_button: Button = $CreditsPanel/VBoxContainer/BackButton

@onready var settings_panel: Control = $SettingsPanel
@onready var settings_back_button: Button = $SettingsPanel/BackContainer/SettingsBackButton
@onready var music_slider: HSlider = $SettingsPanel/MusicContainer/MusicSlider
@onready var sfx_slider: HSlider = $SettingsPanel/SfxContainer/SfxSlider

# =========================================================
# NÓS - CARREGAMENTO
# =========================================================

@onready var loading_screen: Control = $LoadingScreen
@onready var loading_logo: TextureRect = $LoadingScreen/LoadingContainer/LoadingVBox/LogoHolder/LoadingLogo
@onready var loading_bar: ProgressBar = $LoadingScreen/LoadingContainer/LoadingVBox/LoadingBar
@onready var loading_text: Label = $LoadingScreen/LoadingContainer/LoadingVBox/LoadingText
@onready var loading_percent: Label = $LoadingScreen/LoadingContainer/LoadingVBox/LoadingPercent
@onready var loading_tip: Label = $LoadingScreen/LoadingContainer/LoadingVBox/LoadingTip

# =========================================================
# ESTADOS / TWEENS
# =========================================================

var active_panel: Control = null
var is_closing_panel := false
var is_loading := false
var is_prologue_open: bool = false
var panel_tween: Tween
var menu_visibility_tween: Tween
var panel_base_positions: Dictionary = {}
var loading_tween: Tween

var menu_logo_intro_tween: Tween
var menu_logo_float_tween: Tween
var menu_logo_glow_tween: Tween
var menu_logo_initial_position := Vector2.ZERO

var logo_intro_tween: Tween
var logo_tween: Tween
var logo_glow_tween: Tween
var logo_initial_position := Vector2.ZERO

var loading_tip_tween: Tween
var last_tip_index := -1

# Cada botão mantém seu próprio Tween, sem interferir nos demais.
var button_tweens: Dictionary = {}
var button_intro_tweens: Array[Tween] = []
var buttons_intro_playing := false

# =========================================================
# INICIALIZAÇÃO
# =========================================================

func _ready() -> void:
	credits_panel.hide()
	settings_panel.hide()
	loading_screen.hide()
	credits_panel.modulate.a = 1.0
	settings_panel.modulate.a = 0.0
	loading_screen.modulate.a = 0.0

	_setup_panel(settings_panel)
	panel_base_positions[settings_panel] = settings_panel.position
	_load_settings()
	# Áudio inicial do menu
	AudioManager.stop_ambience()
	AudioManager.play_music("menu_music")

	start_button.pressed.connect(_on_start_pressed)
	settings_button.pressed.connect(_on_settings_pressed)
	credits_button.pressed.connect(_on_credits_pressed)
	settings_back_button.pressed.connect(_on_settings_back_pressed)
	credits_back_button.pressed.connect(_on_credits_back_pressed)
	music_slider.value_changed.connect(_on_music_changed)
	sfx_slider.value_changed.connect(_on_sfx_changed)
	loading_bar.value_changed.connect(_on_loading_progress_changed)

	loading_bar.value = 0.0
	loading_percent.text = "0%"
	logo_initial_position = loading_logo.position
	menu_logo_initial_position = menu_logo.position
	menu_logo.pivot_offset = menu_logo.size / 2.0
	loading_logo.pivot_offset = loading_logo.size / 2.0
	menu_logo.resized.connect(func() -> void: menu_logo.pivot_offset = menu_logo.size / 2.0)
	loading_logo.resized.connect(func() -> void: loading_logo.pivot_offset = loading_logo.size / 2.0)

	_setup_button_animations()
	_setup_menu_audio()
	_start_menu_logo_animation()
	_animate_buttons_intro()
	print("Guardião da Amazônia - Menu inicializado!")

func _exit_tree() -> void:
	if panel_tween and panel_tween.is_running():
		panel_tween.kill()
	if menu_visibility_tween and menu_visibility_tween.is_running():
		menu_visibility_tween.kill()
	_stop_menu_logo_animation()
	_stop_logo_animation()
	_stop_loading_tips()
	for button in button_tweens.keys():
		var tween: Tween = button_tweens[button]
		if tween and tween.is_running():
			tween.kill()
	for tween in button_intro_tweens:
		if tween and tween.is_running():
			tween.kill()

# =========================================================
# LOGO DO MENU PRINCIPAL
# =========================================================

func _start_menu_logo_animation() -> void:
	_stop_menu_logo_animation()
	menu_logo_initial_position = menu_logo.position
	menu_logo.scale = Vector2(0.9, 0.9)
	menu_logo.modulate = Color(1.0, 1.0, 1.0, 0.0)

	menu_logo_intro_tween = create_tween().set_parallel(true)
	menu_logo_intro_tween.tween_property(
		menu_logo, "scale", Vector2.ONE, MENU_LOGO_INTRO_DURATION
	).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	menu_logo_intro_tween.tween_property(
		menu_logo, "modulate:a", 1.0, MENU_LOGO_INTRO_DURATION
	)
	await menu_logo_intro_tween.finished
	if not is_inside_tree():
		return
	_start_menu_logo_float()
	_start_menu_logo_glow()

func _start_menu_logo_float() -> void:
	menu_logo_float_tween = create_tween().set_loops()
	menu_logo_float_tween.tween_property(
		menu_logo, "position:y",
		menu_logo_initial_position.y - MENU_LOGO_FLOAT_DISTANCE,
		MENU_LOGO_FLOAT_DURATION
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	menu_logo_float_tween.tween_property(
		menu_logo, "position:y", menu_logo_initial_position.y,
		MENU_LOGO_FLOAT_DURATION
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _start_menu_logo_glow() -> void:
	menu_logo_glow_tween = create_tween().set_loops()
	menu_logo_glow_tween.tween_property(
		menu_logo, "modulate", Color(1.08, 1.08, 1.08, 1.0),
		MENU_LOGO_GLOW_DURATION
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	menu_logo_glow_tween.tween_property(
		menu_logo, "modulate", Color.WHITE, MENU_LOGO_GLOW_DURATION
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _stop_menu_logo_animation() -> void:
	if menu_logo_intro_tween and menu_logo_intro_tween.is_running():
		menu_logo_intro_tween.kill()
	if menu_logo_float_tween and menu_logo_float_tween.is_running():
		menu_logo_float_tween.kill()
	if menu_logo_glow_tween and menu_logo_glow_tween.is_running():
		menu_logo_glow_tween.kill()

# =========================================================
# BOTÕES - ENTRADA, HOVER E TOQUE (ANDROID)
# =========================================================

func _menu_buttons() -> Array[Button]:
	return [start_button, settings_button, credits_button]


func _setup_button_animations() -> void:
	for button in _menu_buttons():
		button.pivot_offset = button.size / 2.0
		button.resized.connect(_on_button_resized.bind(button))
		button.mouse_entered.connect(_on_button_mouse_entered.bind(button))
		button.mouse_exited.connect(_on_button_mouse_exited.bind(button))
		button.button_down.connect(_on_button_down.bind(button))
		button.button_up.connect(_on_button_up.bind(button))


func _on_button_resized(button: Button) -> void:
	button.pivot_offset = button.size / 2.0


func _can_animate_button(button: Button) -> bool:
	return not button.disabled and not buttons_intro_playing \
		and not is_loading and active_panel == null and not is_closing_panel


func _on_button_mouse_entered(button: Button) -> void:
	# Hover apenas em dispositivos com mouse; no celular, vale o toque.
	if _can_animate_button(button) and not button.button_pressed:
		_animate_button_scale(button, BUTTON_HOVER_SCALE)


func _on_button_mouse_exited(button: Button) -> void:
	if _can_animate_button(button):
		_animate_button_scale(button, Vector2.ONE)


func _on_button_down(button: Button) -> void:
	if _can_animate_button(button):
		_animate_button_scale(button, BUTTON_PRESSED_SCALE)


func _on_button_up(button: Button) -> void:
	if _can_animate_button(button):
		# Não manter hover após levantar o dedo no Android.
		# Para mouse e toque, retornar sempre à escala normal é previsível.
		_animate_button_scale(button, Vector2.ONE)


func _animate_button_scale(button: Button, target: Vector2) -> void:
	if button_tweens.has(button):
		var previous: Tween = button_tweens[button]
		if previous and previous.is_running():
			previous.kill()
	var tween := create_tween()
	button_tweens[button] = tween
	tween.tween_property(button, "scale", target, BUTTON_ANIMATION_DURATION) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _animate_buttons_intro() -> void:
	buttons_intro_playing = true
	var buttons := _menu_buttons()
	for button in buttons:
		button.pivot_offset = button.size / 2.0
		button.scale = Vector2(0.85, 0.85)
		button.modulate.a = 0.0
		button.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var longest_time := 0.0
	for i in range(buttons.size()):
		var button: Button = buttons[i]
		var delay := float(i) * BUTTON_INTRO_DELAY
		longest_time = delay + BUTTON_INTRO_DURATION
		var tween := create_tween().set_parallel(true)
		button_intro_tweens.append(tween)
		tween.tween_property(button, "scale", Vector2.ONE, BUTTON_INTRO_DURATION) \
			.set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_property(button, "modulate:a", 1.0, BUTTON_INTRO_DURATION) \
			.set_delay(delay)

	await get_tree().create_timer(longest_time).timeout
	if not is_inside_tree():
		return
	buttons_intro_playing = false
	for button in buttons:
		button.scale = Vector2.ONE
		button.modulate.a = 1.0
		button.mouse_filter = Control.MOUSE_FILTER_STOP


func _reset_button_scales() -> void:
	for button in _menu_buttons():
		if button_tweens.has(button):
			var tween: Tween = button_tweens[button]
			if tween and tween.is_running():
				tween.kill()
		button.scale = Vector2.ONE


# =========================================================
# PAINÉIS DE CRÉDITOS E CONFIGURAÇÕES
# =========================================================

func _setup_panel(panel: Control) -> void:
	panel.pivot_offset = panel.size / 2.0
	panel.resized.connect(func() -> void:
		panel.pivot_offset = panel.size / 2.0
	)


func _animate_menu_visibility(show_menu: bool) -> void:
	# Não interromper a flutuação da logo: apenas esconde seu contêiner.
	if menu_visibility_tween and menu_visibility_tween.is_running():
		menu_visibility_tween.kill()

	if show_menu:
		logo_container.show()
		menu_container.show()

	var target_alpha: float = 1.0 if show_menu else 0.0
	menu_visibility_tween = create_tween().set_parallel(true)
	menu_visibility_tween.tween_property(
		logo_container, "modulate:a", target_alpha, MENU_FADE_DURATION
	)
	menu_visibility_tween.tween_property(
		menu_container, "modulate:a", target_alpha, MENU_FADE_DURATION
	)

	# O callback só roda no fim do fade, nunca antes dele.
	if not show_menu:
		menu_visibility_tween.chain().tween_callback(func() -> void:
			logo_container.hide()
			menu_container.hide()
		)


func _open_panel(panel: Control) -> void:
	if is_loading or is_closing_panel or active_panel != null:
		return

	if panel_tween and panel_tween.is_running():
		panel_tween.kill()

	active_panel = panel
	_set_menu_buttons_enabled(false)
	_reset_button_scales()
	_animate_menu_visibility(false)

	# Usar a posição do painel em repouso (antes de qualquer Tween).
	var base_position: Vector2 = panel_base_positions[panel]
	panel.position = base_position + Vector2(0.0, PANEL_SLIDE_DISTANCE)
	panel.pivot_offset = panel.size / 2.0
	panel.scale = Vector2.ONE
	panel.modulate.a = 0.0
	panel.show()

	panel_tween = create_tween().set_parallel(true)
	panel_tween.tween_property(
		panel, "modulate:a", 1.0, PANEL_ANIMATION_DURATION
	)
	panel_tween.tween_property(
		panel, "position", base_position, PANEL_ANIMATION_DURATION
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _close_panel() -> void:
	if active_panel == null or is_closing_panel:
		return

	is_closing_panel = true
	if panel_tween and panel_tween.is_running():
		panel_tween.kill()

	var closing_panel: Control = active_panel
	active_panel = null
	var base_position: Vector2 = panel_base_positions[closing_panel]

	panel_tween = create_tween().set_parallel(true)
	panel_tween.tween_property(
		closing_panel, "modulate:a", 0.0, PANEL_ANIMATION_DURATION
	)
	panel_tween.tween_property(
		closing_panel, "position",
		base_position + Vector2(0.0, PANEL_SLIDE_DISTANCE),
		PANEL_ANIMATION_DURATION
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)

	panel_tween.chain().tween_callback(func() -> void:
		closing_panel.hide()
		closing_panel.position = base_position
		closing_panel.modulate.a = 0.0
		is_closing_panel = false
		_set_menu_buttons_enabled(true)
		_animate_menu_visibility(true)
	)


func _set_menu_buttons_enabled(enabled: bool) -> void:
	start_button.disabled = not enabled
	settings_button.disabled = not enabled
	credits_button.disabled = not enabled

# Créditos: SEM Tween, sem alterações de posição ou escala.
# Apenas alternar visibilidade, preservando o layout do PanelContainer.
func _on_credits_pressed() -> void:
	if is_loading or is_closing_panel or active_panel != null:
		return
	if menu_visibility_tween and menu_visibility_tween.is_running():
		menu_visibility_tween.kill()
	active_panel = credits_panel
	_set_menu_buttons_enabled(false)
	_reset_button_scales()
	logo_container.hide()
	menu_container.hide()
	credits_panel.scale = Vector2.ONE
	credits_panel.modulate = Color.WHITE
	credits_panel.show()

func _on_credits_back_pressed() -> void:
	if active_panel != credits_panel:
		return
	credits_panel.hide()
	active_panel = null
	logo_container.modulate.a = 1.0
	menu_container.modulate.a = 1.0
	logo_container.show()
	menu_container.show()
	_set_menu_buttons_enabled(true)

func _on_settings_pressed() -> void:
	_open_panel(settings_panel)

func _on_settings_back_pressed() -> void:
	_close_panel()


# =========================================================
# PRÓLOGO — ABRIR ANTES DO JOGO
# =========================================================

func _on_start_pressed() -> void:
	if is_loading or is_prologue_open:
		return

	if active_panel != null or is_closing_panel:
		return

	if not ResourceLoader.exists(PROLOGUE_SCENE_PATH):
		push_error(
            "Prólogo não encontrado: "
			+ PROLOGUE_SCENE_PATH
		)
		return

	var prologue_scene: PackedScene = \
		load(PROLOGUE_SCENE_PATH) as PackedScene

	if prologue_scene == null:
		push_error("Falha ao carregar o prólogo.")
		return

	var prologue: Control = \
		prologue_scene.instantiate() as Control

	if prologue == null:
		push_error(
            "A raiz do prólogo deve ser Control."
		)
		return

	if not prologue.has_signal("prologue_finished"):
		push_error(
            "Sinal prologue_finished não encontrado."
		)
		prologue.free()
		return

	# O prólogo avisa ao menu quando terminar.
	prologue.set("opened_from_menu", true)

	prologue.connect(
		"prologue_finished",
		_on_prologue_finished.bind(prologue)
	)

	is_prologue_open = true
	# Para a música do menu ao abrir o prólogo.
	AudioManager.stop_music()

	_set_menu_buttons_enabled(false)

	# Aparece sobre o menu.
	add_child(prologue)

	prologue.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)


# =========================================================
# PRÓLOGO CONCLUÍDO — CARREGAR JOGO
# =========================================================

func _on_prologue_finished(
	prologue: Control
) -> void:
	if not is_prologue_open:
		return

	is_prologue_open = false

	if is_instance_valid(prologue):
		remove_child(prologue)
		prologue.queue_free()

	# Reutiliza o carregamento original do menu.
		_start_game_loading()


# =========================================================
# INICIAR JOGO / TELA DE CARREGAMENTO
# =========================================================

func _start_game_loading() -> void:
	if is_loading or active_panel != null or is_closing_panel:
		return
	if not ResourceLoader.exists(GAME_SCENE_PATH):
		push_error("Cena não encontrada: " + GAME_SCENE_PATH)
		return

	is_loading = true
	AudioManager.play_music("loading_music")
	_set_menu_buttons_enabled(false)
	_reset_button_scales()
	loading_bar.value = 0.0
	loading_percent.text = "0%"
	loading_text.text = "Preparando sua aventura..."
	loading_screen.modulate.a = 0.0
	loading_screen.show()
	var start_time: int = Time.get_ticks_msec()

	_start_logo_animation()
	_animate_logo_intro()
	_start_loading_tips()
	if loading_tween and loading_tween.is_running():
		loading_tween.kill()
	loading_tween = create_tween()
	loading_tween.tween_property(
		loading_screen, "modulate:a", 1.0, LOADING_FADE_DURATION
	)

	var error: Error = ResourceLoader.load_threaded_request(GAME_SCENE_PATH)
	if error != OK:
		await _loading_failed("Não foi possível iniciar o carregamento.")
		return
	await loading_tween.finished
	await _wait_for_game_scene(start_time)

func _animate_logo_intro() -> void:
	if logo_intro_tween and logo_intro_tween.is_running():
		logo_intro_tween.kill()
	if logo_glow_tween and logo_glow_tween.is_running():
		logo_glow_tween.kill()
	loading_logo.pivot_offset = loading_logo.size / 2.0
	loading_logo.scale = Vector2(0.9, 0.9)
	loading_logo.modulate = Color(1.0, 1.0, 1.0, 0.0)
	logo_intro_tween = create_tween().set_parallel(true)
	logo_intro_tween.tween_property(
		loading_logo, "scale", Vector2.ONE, LOGO_INTRO_DURATION
	).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	logo_intro_tween.tween_property(
		loading_logo, "modulate:a", 1.0, LOGO_INTRO_DURATION
	)
	await logo_intro_tween.finished
	if is_inside_tree() and is_loading:
		_start_logo_glow()

func _start_logo_animation() -> void:
	if logo_tween and logo_tween.is_running():
		logo_tween.kill()
	logo_initial_position = loading_logo.position
	logo_tween = create_tween().set_loops()
	logo_tween.tween_property(
		loading_logo, "position:y", logo_initial_position.y - LOGO_FLOAT_DISTANCE,
		LOGO_FLOAT_DURATION
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	logo_tween.tween_property(
		loading_logo, "position:y", logo_initial_position.y,
		LOGO_FLOAT_DURATION
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _start_logo_glow() -> void:
	if logo_glow_tween and logo_glow_tween.is_running():
		logo_glow_tween.kill()
	logo_glow_tween = create_tween().set_loops()
	logo_glow_tween.tween_property(
		loading_logo, "modulate", Color(1.12, 1.12, 1.12, 1.0),
		LOGO_GLOW_DURATION
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	logo_glow_tween.tween_property(
		loading_logo, "modulate", Color.WHITE, LOGO_GLOW_DURATION
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _stop_logo_animation() -> void:
	if logo_tween and logo_tween.is_running():
		logo_tween.kill()
	if logo_intro_tween and logo_intro_tween.is_running():
		logo_intro_tween.kill()
	if logo_glow_tween and logo_glow_tween.is_running():
		logo_glow_tween.kill()
	loading_logo.position = logo_initial_position
	loading_logo.scale = Vector2.ONE
	loading_logo.modulate = Color.WHITE

func _on_loading_progress_changed(value: float) -> void:
	loading_percent.text = "%d%%" % int(value)

func _wait_for_game_scene(start_time: int) -> void:
	var progress: Array = []
	var game_scene: PackedScene = null
	while true:
		var status: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(
			GAME_SCENE_PATH, progress
		)
		match status:
			ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				if not progress.is_empty():
					var target: float = clampf(float(progress[0]) * 90.0, 0.0, 90.0)
					loading_bar.value = move_toward(
						loading_bar.value, target, get_process_delta_time() * 45.0
					)
			ResourceLoader.THREAD_LOAD_LOADED:
				game_scene = ResourceLoader.load_threaded_get(GAME_SCENE_PATH) as PackedScene
				if game_scene == null:
					await _loading_failed("Erro ao obter a cena principal.")
					return
				break
			ResourceLoader.THREAD_LOAD_FAILED, ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				await _loading_failed("Falha durante o carregamento.")
				return
		await get_tree().process_frame

	loading_text.text = "Explorando a floresta..."
	var elapsed: float = (Time.get_ticks_msec() - start_time) / 1000.0
	var remaining: float = maxf(0.0, MIN_LOADING_TIME - LOADING_FINISH_DELAY - elapsed)
	var progress_tween: Tween = create_tween()
	progress_tween.tween_property(
		loading_bar, "value", 100.0, maxf(0.1, remaining)
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await progress_tween.finished

	loading_bar.value = 100.0
	loading_text.text = "Aventura pronta!"
	await get_tree().create_timer(LOADING_FINISH_DELAY).timeout
	_stop_loading_tips()
	_stop_logo_animation()

	# SceneTransition é uma cena registrada como Autoload.
	var transition: Node = get_node_or_null("/root/SceneTransition")
	if transition == null or not transition.has_method("transition_to_scene"):
		await _loading_failed("Autoload SceneTransition não encontrado.")
		return
	transition.call("transition_to_scene", game_scene)

func _loading_failed(message: String) -> void:
	push_error(message)
	is_loading = false
	AudioManager.play_music("menu_music")
	loading_text.text = message
	_stop_logo_animation()
	_stop_loading_tips()
	await get_tree().create_timer(1.5).timeout
	if not is_inside_tree():
		return
	if loading_tween and loading_tween.is_running():
		loading_tween.kill()
	loading_tween = create_tween()
	loading_tween.tween_property(
		loading_screen, "modulate:a", 0.0, LOADING_FADE_DURATION
	)
	await loading_tween.finished
	loading_screen.hide()
	_set_menu_buttons_enabled(true)

# =========================================================
# DICAS EDUCATIVAS
# =========================================================

func _show_random_loading_tip() -> void:
	if LOADING_TIPS.is_empty():
		return
	var index: int = randi_range(0, LOADING_TIPS.size() - 1)
	if LOADING_TIPS.size() > 1:
		while index == last_tip_index:
			index = randi_range(0, LOADING_TIPS.size() - 1)
	last_tip_index = index
	loading_tip.text = LOADING_TIPS[index]

func _start_loading_tips() -> void:
	if loading_tip_tween and loading_tip_tween.is_running():
		loading_tip_tween.kill()
	loading_tip.modulate.a = 1.0
	_show_random_loading_tip()
	loading_tip_tween = create_tween().set_loops()
	loading_tip_tween.tween_interval(LOADING_TIP_INTERVAL)
	loading_tip_tween.tween_property(loading_tip, "modulate:a", 0.0, 0.25)
	loading_tip_tween.tween_callback(_show_random_loading_tip)
	loading_tip_tween.tween_property(loading_tip, "modulate:a", 1.0, 0.25)

func _stop_loading_tips() -> void:
	if loading_tip_tween and loading_tip_tween.is_running():
		loading_tip_tween.kill()
	loading_tip.modulate.a = 1.0

# =========================================================
# ÁUDIO E PREFERÊNCIAS (SEM SELEÇÃO DE IDIOMA)
# =========================================================

func _on_music_changed(value: float) -> void:
	_set_bus_volume("Music", value)
	_save_settings()

func _on_sfx_changed(value: float) -> void:
	_set_bus_volume("SFX", value)
	_save_settings()

func _set_bus_volume(bus_name: String, value: float) -> void:
	var bus_index: int = AudioServer.get_bus_index(bus_name)
	if bus_index == -1:
		push_warning("Barramento não encontrado: " + bus_name)
		return
	var normalized: float = clampf(value / 100.0, 0.0, 1.0)
	AudioServer.set_bus_volume_db(bus_index, linear_to_db(maxf(normalized, 0.0001)))
	AudioServer.set_bus_mute(bus_index, normalized <= 0.0)

func _save_settings() -> void:
	var config := ConfigFile.new()
	config.set_value("audio", "music_volume", music_slider.value)
	config.set_value("audio", "sfx_volume", sfx_slider.value)
	var error: Error = config.save(SETTINGS_SAVE_PATH)
	if error != OK:
		push_warning("Erro ao salvar configurações: %s" % error)

func _load_settings() -> void:
	var config := ConfigFile.new()
	var error: Error = config.load(SETTINGS_SAVE_PATH)
	var music_volume: float = DEFAULT_MUSIC_VOLUME
	var sfx_volume: float = DEFAULT_SFX_VOLUME
	if error == OK:
		music_volume = float(config.get_value("audio", "music_volume", DEFAULT_MUSIC_VOLUME))
		sfx_volume = float(config.get_value("audio", "sfx_volume", DEFAULT_SFX_VOLUME))
	elif error != ERR_FILE_NOT_FOUND:
		push_warning("Não foi possível ler as configurações salvas.")
	music_slider.set_value_no_signal(clampf(music_volume, 0.0, 100.0))
	sfx_slider.set_value_no_signal(clampf(sfx_volume, 0.0, 100.0))
	_set_bus_volume("Music", music_slider.value)
	_set_bus_volume("SFX", sfx_slider.value)


# =========================================================
# AUDIO — MENU PRINCIPAL
# =========================================================

func _setup_menu_audio() -> void:
	var buttons: Array[Button] = [
		start_button,
		settings_button,
		credits_button,
		settings_back_button,
		credits_back_button
	]

	for button in buttons:
		button.pressed.connect(_play_menu_button_sfx)


func _play_menu_button_sfx() -> void:
	AudioManager.play_sfx("ui_click", -4.0)
