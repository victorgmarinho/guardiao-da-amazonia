extends Node

# =========================================================
# GUARDIAO DA AMAZONIA — AUDIO MANAGER
# Godot 4.x | Autoload: AudioManager
#
# Funciona mesmo antes de os arquivos de audio existirem.
# Os arquivos devem usar um dos formatos: .ogg, .wav ou .mp3.
# =========================================================

const MAX_SIMULTANEOUS_SFX: int = 12

const AUDIO_BASE_PATHS: Dictionary = {
	"menu_music": "res://assets/audio/music/menu_theme",
	"prologue_music": "res://assets/audio/music/prologue_theme",
	"loading_music": "res://assets/audio/music/loading_theme",
	"epilogue_music": "res://assets/audio/music/epilogue_theme",
	"gameplay_music": "res://assets/audio/music/gameplay_theme",
	"ui_click": "res://assets/audio/sfx/ui/ui_click",
	"food_pickup": "res://assets/audio/sfx/food/food_pickup",
	"new_order": "res://assets/audio/sfx/customers/new_order",
	"order_success": "res://assets/audio/sfx/customers/order_success",
	"order_error": "res://assets/audio/sfx/customers/order_error",
	"time_warning": "res://assets/audio/sfx/alerts/time_warning",
	"victory": "res://assets/audio/sfx/results/victory",
	"defeat_music": "res://assets/audio/music/defeat_theme",
	"amazon_ambience": "res://assets/audio/ambience/amazon_river"
}

const AUDIO_EXTENSIONS: Array[String] = [".ogg", ".wav", ".mp3"]

var music_player: AudioStreamPlayer
var ambience_player: AudioStreamPlayer

var current_music: String = ""
var current_ambience: String = ""

var cached_streams: Dictionary = {}
var active_sfx: Array[AudioStreamPlayer] = []


# =========================================================
# INICIALIZACAO
# =========================================================

func _ready() -> void:
	# UI continua emitindo cliques enquanto a missão está pausada.
	process_mode = Node.PROCESS_MODE_ALWAYS
	music_player = AudioStreamPlayer.new()
	music_player.name = "MusicPlayer"
	music_player.bus = &"Music"
	add_child(music_player)
	music_player.finished.connect(_on_music_finished)

	ambience_player = AudioStreamPlayer.new()
	ambience_player.name = "AmbiencePlayer"
	ambience_player.bus = &"SFX"
	add_child(ambience_player)
	ambience_player.finished.connect(_on_ambience_finished)

	# Os barramentos devem ser criados/salvos no painel Audio do Godot.
	for bus_name in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			push_warning(
				("AudioManager: barramento '%s' nao encontrado. "
				 + "Crie-o no painel Audio do Godot.") % bus_name
			)

	_apply_saved_volumes()
	print("AudioManager pronto. Arquivos de audio ainda sao opcionais.")


# =========================================================
# ENCONTRAR ARQUIVOS (SEM ERRO SE AINDA NAO EXISTIREM)
# =========================================================

func _get_stream(event_name: String) -> AudioStream:
	if cached_streams.has(event_name):
		return cached_streams[event_name] as AudioStream

	if not AUDIO_BASE_PATHS.has(event_name):
		push_warning("AudioManager: evento desconhecido: " + event_name)
		return null

	var base_path: String = String(AUDIO_BASE_PATHS[event_name])

	for extension in AUDIO_EXTENSIONS:
		var full_path: String = base_path + extension

		if not ResourceLoader.exists(full_path):
			continue

		var resource: Resource = load(full_path)

		if resource is AudioStream:
			var stream: AudioStream = resource as AudioStream
			cached_streams[event_name] = stream
			return stream

	# Falta de arquivos e normal nesta fase do projeto.
	return null


# =========================================================
# MUSICA
# =========================================================

func play_music(event_name: String) -> void:
	if current_music == event_name and music_player.playing:
		return

	music_player.stop()
	current_music = ""

	var stream: AudioStream = _get_stream(event_name)

	if stream == null:
		music_player.stream = null
		return

	music_player.stream = stream
	current_music = event_name
	music_player.play()


func stop_music() -> void:
	current_music = ""
	music_player.stop()


func _on_music_finished() -> void:
	if current_music == "defeat_music":
		return
	if current_music != "" and music_player.stream != null:
		music_player.play()


# =========================================================
# AMBIENTACAO (RIO / NATUREZA)
# =========================================================

func play_ambience(event_name: String) -> void:
	if current_ambience == event_name and ambience_player.playing:
		return

	ambience_player.stop()
	current_ambience = ""

	var stream: AudioStream = _get_stream(event_name)

	if stream == null:
		ambience_player.stream = null
		return

	ambience_player.stream = stream
	ambience_player.volume_db = -8.0
	current_ambience = event_name
	ambience_player.play()


func stop_ambience() -> void:
	current_ambience = ""
	ambience_player.stop()


func _on_ambience_finished() -> void:
	if current_ambience != "" and ambience_player.stream != null:
		ambience_player.play()


# =========================================================
# EFEITOS SONOROS — PERMITE SONS SIMULTANEOS
# =========================================================

func play_sfx(event_name: String, volume_db: float = 0.0) -> void:
	var stream: AudioStream = _get_stream(event_name)

	if stream == null:
		return

	if active_sfx.size() >= MAX_SIMULTANEOUS_SFX:
		return

	var player: AudioStreamPlayer = AudioStreamPlayer.new()
	player.bus = &"SFX"
	player.stream = stream
	player.volume_db = volume_db
	add_child(player)

	active_sfx.append(player)
	player.finished.connect(_on_sfx_finished.bind(player))
	player.play()


func _on_sfx_finished(player: AudioStreamPlayer) -> void:
	active_sfx.erase(player)

	if is_instance_valid(player):
		player.queue_free()




# =========================================================
# VOLUMES SALVOS — COMPATIVEL COM OS SLIDERS DO MENU
# =========================================================

func _apply_saved_volumes() -> void:
	var config: ConfigFile = ConfigFile.new()

	if config.load("user://settings.cfg") != OK:
		return

	_apply_bus_volume(
		"Music",
		float(config.get_value("audio", "music_volume", 70.0))
	)
	_apply_bus_volume(
		"SFX",
		float(config.get_value("audio", "sfx_volume", 85.0))
	)


func _apply_bus_volume(bus_name: String, percentage: float) -> void:
	var index: int = AudioServer.get_bus_index(bus_name)

	if index == -1:
		return

	var normalized: float = clampf(percentage / 100.0, 0.0, 1.0)
	AudioServer.set_bus_volume_db(
		index,
		linear_to_db(maxf(normalized, 0.0001))
	)
	AudioServer.set_bus_mute(index, normalized <= 0.0)


# =========================================================
# DIAGNOSTICO
# =========================================================

func get_missing_audio_events() -> Array[String]:
	var missing: Array[String] = []

	for event_name in AUDIO_BASE_PATHS.keys():
		var key: String = String(event_name)

		if _get_stream(key) == null:
			missing.append(key)

	return missing


# Pausa música e ambiente sem reiniciar suas posições de reprodução.
# Os efeitos ui_click continuam ativos no barramento SFX.
func set_gameplay_audio_paused(paused: bool) -> void:
	if is_instance_valid(music_player):
		music_player.stream_paused = paused
	if is_instance_valid(ambience_player):
		ambience_player.stream_paused = paused
