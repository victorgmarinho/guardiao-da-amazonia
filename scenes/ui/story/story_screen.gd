extends Control

# O menu aguarda este sinal antes de iniciar a tela de carregamento.
signal prologue_finished

# Ativado pelo menu quando o prólogo é exibido sobre a cena inicial.
var opened_from_menu: bool = false

# =========================================================
# MODO DA HISTÓRIA
# =========================================================

enum ScreenMode {
	PROLOGUE,
	EPILOGUE_VICTORY
}

@export_category("História")
@export var screen_mode: ScreenMode = ScreenMode.PROLOGUE
@export var allow_skip: bool = true

@export_category("Cenas de destino")
@export_file("*.tscn") var gameplay_scene_path: String = "res://scenes/market/main.tscn"
@export_file("*.tscn") var menu_scene_path: String = "res://scenes/ui/main_menu/main_menu.tscn"


# =========================================================
# REFERÊNCIAS — ÁRVORE DE NÓS ATUAL
# =========================================================

@onready var title_label: Label = \
	$StoryPanel/MarginContainer/Content/TitleLabel

@onready var body_label: Label = \
	$StoryPanel/MarginContainer/Content/BodyLabel

@onready var page_label: Label = \
	$StoryPanel/MarginContainer/Content/PageLabel

@onready var back_button: Button = \
	$StoryPanel/MarginContainer/Content/ButtonsRow/BackButton

@onready var skip_button: Button = \
	$StoryPanel/MarginContainer/Content/ButtonsRow/SkipButton

@onready var next_button: Button = \
	$StoryPanel/MarginContainer/Content/ButtonsRow/NextButton


# =========================================================
# PÁGINAS DO PRÓLOGO
# =========================================================

const PROLOGUE_PAGES = [
	{
		"title": "Bem-vindo, Guardião!",
		"body": "Em uma comunidade ribeirinha da Amazônia, os moradores precisam de ajuda para escolher alimentos para suas refeições.\n\nVocê será o Guardião da Amazônia e terá a missão de ajudar essa comunidade!"
	},
	{
		"title": "Sua missão",
		"body": "Observe o pedido de cada morador, visite as barracas e escolha os alimentos corretos.\n\nColoque os itens na mochila, selecione-os e entregue ao cliente para ganhar pontos."
	},
	{
		"title": "Atenção aos alimentos!",
		"body": "Ao longo do jogo, você conhecerá grupos alimentares e aprenderá a identificar alimentos próprios e impróprios para consumo.\n\nComplete os 26 pedidos antes que o tempo acabe!"
	}
]


# =========================================================
# PÁGINAS DO EPÍLOGO (VITÓRIA)
# =========================================================

const EPILOGUE_VICTORY_PAGES = [
	{
		"title": "Missão cumprida!",
		"body": "Parabéns, Guardião!\n\nVocê concluiu os pedidos e ajudou a comunidade a fazer escolhas alimentares mais conscientes."
	},
	{
		"title": "O que você aprendeu",
		"body": "Durante essa jornada, você reconheceu diferentes grupos alimentares e precisou observar a qualidade dos alimentos.\n\nEscolhas seguras e variadas ajudam a cuidar da saúde!"
	},
	{
		"title": "Até a próxima!",
		"body": "Seu trabalho fez a diferença para a comunidade.\n\nContinue aprendendo sobre alimentação saudável e ajudando a cuidar da nossa Amazônia!"
	}
]


# =========================================================
# ESTADO
# =========================================================

var pages: Array[Dictionary] = []
var current_page: int = 0
var changing_scene: bool = false


# =========================================================
# INICIALIZAÇÃO
# =========================================================

func _ready() -> void:
	# Conectamos primeiro para não perder o clique na troca de cena.
	back_button.pressed.connect(_play_story_button_sfx)
	skip_button.pressed.connect(_play_story_button_sfx)
	next_button.pressed.connect(_play_story_button_sfx)
	if screen_mode == ScreenMode.PROLOGUE:
		AudioManager.play_music("prologue_music")
	else:
		AudioManager.play_music("epilogue_music")
	back_button.pressed.connect(_on_back_button_pressed)
	skip_button.pressed.connect(_on_skip_button_pressed)
	next_button.pressed.connect(_on_next_button_pressed)

	# Preserva a fonte e as cores configuradas no Inspector.
	body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	body_label.size_flags_vertical = Control.SIZE_EXPAND_FILL

	_load_pages()
	_update_page()


# =========================================================
# SELEÇÃO DO CONTEÚDO
# =========================================================

func _load_pages() -> void:
	pages.clear()
	current_page = 0

	match screen_mode:
		ScreenMode.PROLOGUE:
			for page in PROLOGUE_PAGES:
				pages.append(page.duplicate(true))

		ScreenMode.EPILOGUE_VICTORY:
			for page in EPILOGUE_VICTORY_PAGES:
				pages.append(page.duplicate(true))

	if pages.is_empty():
		push_error("StoryScreen: nenhuma página foi configurada.")


# =========================================================
# ATUALIZAÇÃO DA TELA
# =========================================================

func _update_page() -> void:
	if pages.is_empty():
		title_label.text = "História indisponível"
		body_label.text = "Não foi possível carregar o conteúdo."
		page_label.text = ""
		back_button.disabled = true
		skip_button.disabled = true
		next_button.disabled = true
		return

	current_page = clampi(current_page, 0, pages.size() - 1)

	var page: Dictionary = pages[current_page]

	title_label.text = str(page.get("title", ""))
	body_label.text = str(page.get("body", ""))
	page_label.text = "%d/%d" % [current_page + 1, pages.size()]

	back_button.disabled = current_page == 0
	skip_button.visible = allow_skip and current_page < pages.size() - 1

	if current_page == pages.size() - 1:
		if screen_mode == ScreenMode.PROLOGUE:
			next_button.text = "Começar"
		else:
			next_button.text = "Voltar ao menu"
	else:
		next_button.text = "Próximo"


# =========================================================
# NAVEGAÇÃO
# =========================================================

func _on_back_button_pressed() -> void:
	if changing_scene or pages.is_empty() or current_page <= 0:
		return

	current_page -= 1
	_update_page()


func _on_next_button_pressed() -> void:
	if changing_scene or pages.is_empty():
		return

	if current_page < pages.size() - 1:
		current_page += 1
		_update_page()
	else:
		_finish_story()


func _on_skip_button_pressed() -> void:
	if changing_scene or not allow_skip or pages.is_empty():
		return

	_finish_story()


# =========================================================
# TRANSIÇÃO PARA A PRÓXIMA CENA
# =========================================================

func _finish_story() -> void:
	if changing_scene:
		return

	# Quando aberto sobre o menu, não troca a cena diretamente.
	# O menu recebe o sinal e inicia seu carregamento original.
	if screen_mode == ScreenMode.PROLOGUE and opened_from_menu:
		changing_scene = true
		back_button.disabled = true
		skip_button.disabled = true
		next_button.disabled = true
		prologue_finished.emit()
		return

	var next_scene_path: String = gameplay_scene_path

	if screen_mode == ScreenMode.EPILOGUE_VICTORY:
		next_scene_path = menu_scene_path

	if next_scene_path.is_empty():
		push_error("StoryScreen: caminho da próxima cena está vazio.")
		return

	changing_scene = true

	back_button.disabled = true
	skip_button.disabled = true
	next_button.disabled = true

	var error: int = get_tree().change_scene_to_file(next_scene_path)

	if error != OK:
		push_error("StoryScreen: não foi possível abrir a cena: " + next_scene_path)
		changing_scene = false
		_update_page()


# =========================================================
# TECLADO — ESC VOLTA À PÁGINA ANTERIOR
# =========================================================

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and current_page > 0:
		_on_back_button_pressed()
		get_viewport().set_input_as_handled()


# Clique de navegação das páginas de história.
func _play_story_button_sfx() -> void:
	AudioManager.play_sfx("ui_click", -4.0)
