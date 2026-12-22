extends CanvasLayer
## Livro ao lado da mochila abre o glossário; II ao lado do cronômetro abre a pausa.
## Instancie scenes/ui/pause_glossary_ui.tscn como FILHO DIRETO de Main.
## Não altera os scripts de pedidos, inventário ou barracas.

const GAME_FONT_PATH := "res://assets/fonts/pixelify_sans_variable_wght.ttf"
const BOOK_ICON_PATH := "res://assets/ui/icon_livro_glossario.svg"
const PAUSE_ICON_PATH := "res://assets/ui/botao_configuracoes.png"
const MAIN_MENU_PATH := "res://scenes/ui/main_menu/main_menu.tscn"
const CATEGORY_ALL := "Todos"
const CATEGORIES: Array[String] = [
	"Todos", "Raízes e Grãos", "Proteínas", "Frutas", "Hortaliças"
]

# Textos educativos breves. Os sprites e nomes vêm dos FoodData das barracas.
# Formato: [informação nutricional, cuidado de conservação/preparo].
const FOOD_INFO: Dictionary = {
	"Arroz": ["Fonte de carboidratos, que fornecem energia.", "Guarde o arroz cru em local seco; depois de cozido, refrigere sem demora."],
	"Batata comum": ["Fornece carboidratos, potássio e outros nutrientes.", "Armazene em local fresco e ventilado; evite batatas esverdeadas ou deterioradas."],
	"Batata-doce": ["Fornece carboidratos e fibras; algumas variedades são ricas em carotenoides.", "Guarde em local seco e ventilado e descarte partes com mofo ou podridão."],
	"Macaxeira": ["Também chamada de mandioca; fornece energia por meio do amido.", "Prepare e cozinhe adequadamente; não consuma mandioca crua."],
	"Milho": ["Fornece carboidratos e fibras, além de outros nutrientes.", "Evite espigas ou grãos com sinais de mofo; mantenha o milho fresco sob conservação adequada."],
	"Tapioca": ["Preparada a partir da fécula de mandioca, é fonte de carboidratos.", "Guarde a goma conforme a embalagem e manipule-a com higiene."],
	"Carne de caça": ["Pode fornecer proteínas e ferro, dependendo da espécie e do corte.", "A origem precisa ser legal e segura; cozinhe bem e evite carne sem procedência."],
	"Frango": ["Fonte de proteínas importantes para a manutenção dos tecidos.", "Mantenha refrigerado e cozinhe completamente; evite contaminação cruzada."],
	"Ovo": ["Fornece proteínas, vitaminas e minerais.", "Evite ovos rachados e prepare-os de forma segura, preferindo o cozimento completo."],
	"Jaraqui": ["Peixe amazônico que fornece proteínas e outros nutrientes.", "Conserve resfriado ou congelado e cozinhe adequadamente."],
	"Pacu": ["Peixe que fornece proteínas e gorduras em proporções variáveis.", "Observe a procedência, mantenha refrigerado e cozinhe bem."],
	"Tambaqui": ["Peixe amazônico que fornece proteínas e gorduras.", "Conserve com refrigeração adequada e prepare com higiene."],
	"Açaí": ["Fruto tradicional amazônico que fornece fibras e compostos antioxidantes.", "Consuma apenas açaí processado com boas práticas de higiene e segurança."],
	"Banana": ["Fornece carboidratos, fibras e potássio.", "Evite frutas com mofo ou sinais de deterioração."],
	"Cupuaçu": ["Fruto amazônico que fornece fibras e vitamina C.", "Conserve a polpa refrigerada ou congelada, conforme o preparo."],
	"Laranja": ["Fruta conhecida por fornecer vitamina C.", "Lave a casca antes de cortar e guarde adequadamente após aberta."],
	"Mamão": ["Fornece fibras e vitaminas A e C.", "Lave antes de cortar e mantenha refrigerado depois de aberto."],
	"Manga": ["Fornece vitaminas A e C, além de fibras.", "Higienize antes de cortar e refrigere a fruta depois de aberta."],
	"Melancia": ["Fruta rica em água e que também fornece vitaminas.", "Lave a casca antes de cortar e refrigere os pedaços."],
	"Alface": ["Hortaliça que fornece fibras e pequenas quantidades de vitaminas.", "Higienize corretamente as folhas e conserve sob refrigeração."],
	"Cenoura": ["Rica em betacaroteno, que o organismo pode converter em vitamina A.", "Lave antes do preparo e guarde sob refrigeração."],
	"Jerimum": ["Abóbora que fornece fibras e carotenoides.", "Após cortar, proteja a polpa e mantenha refrigerada."],
	"Tomate": ["Fornece vitamina C e licopeno, um pigmento antioxidante.", "Lave antes de consumir e refrigere depois de cortado."]
}

const COLOR_PANEL := Color("#26382D")
const COLOR_PANEL_ALT := Color("#334B3B")
const COLOR_BORDER := Color("#A27A48")
const COLOR_TEXT := Color("#F8E5B6")
const COLOR_MUTED := Color("#DAE5D8")

const COLOR_BUTTON_GOLD := Color("#D99B28")
const COLOR_BUTTON_HOVER := Color("#F2BD45")
const COLOR_BUTTON_PRESSED := Color("#B87919")
const COLOR_BUTTON_BORDER := Color("ba8200ff")

var _game: Node = null
var _font: Font = null
var _entries: Array[Dictionary] = []
var _visible_entry_indices: Array[int] = []
var _paused_here: bool = false
var _confirm_action: String = ""

var _screen_root: Control
var _pause_button: Button
var _book_button: Button
var _overlay: Control
var _pause_panel: PanelContainer
var _glossary_panel: PanelContainer
var _confirm_panel: PanelContainer
var _category_filter: OptionButton
var _search_input: LineEdit
var _foods_list: ItemList
var _food_title: Label
var _food_group: Label
var _food_icon: TextureRect
var _spoiled_icon: TextureRect
var _food_description: Label
var _food_care: Label


func _enter_tree() -> void:
	# A interface precisa receber toques/cliques mesmo quando a árvore está pausada.
	process_mode = Node.PROCESS_MODE_ALWAYS



func _ready() -> void:
	_game = get_parent()

	if ResourceLoader.exists(GAME_FONT_PATH):
		_font = load(GAME_FONT_PATH) as Font

	_collect_foods()
	_build_interface()

	# Melhora a barra de rolagem no mobile.
	_setup_glossary_scrollbar()

	get_viewport().size_changed.connect(_update_responsive_layout)
	_update_responsive_layout()


func _exit_tree() -> void:
	# Nunca deixe o próximo cenário congelado ao abandonar esta cena.
	if _paused_here:
		get_tree().paused = false
		AudioManager.set_gameplay_audio_paused(false)
		_paused_here = false


func _process(_delta: float) -> void:
	if _pause_button != null and not _paused_here:
		_pause_button.visible = (
			not _game_finished()
			and not _stall_is_open()
		)

	if _book_button != null and not _paused_here:
		_book_button.visible = not _game_finished()


func _game_finished() -> bool:
	if not is_instance_valid(_game):
		return false
	var state: Variant = _game.get("game_finished")
	return state is bool and state


func _collect_foods() -> void:
	_entries.clear()
	if not is_instance_valid(_game):
		return

	var stalls: Array = [
		["StallGraos", "Raízes e Grãos"],
		["StallProteinas", "Proteínas"],
		["StallFrutas", "Frutas"],
		["StallHortalicas", "Hortaliças"]
	]

	for stall_data in stalls:
		var stall: FoodStall = _game.get_node_or_null(str(stall_data[0])) as FoodStall
		if stall == null:
			continue

		for food: FoodData in stall.available_foods:
			if food == null:
				continue

			var details: Array = FOOD_INFO.get(food.item_name, [
				"Alimento presente no mercado da comunidade.",
				"Verifique a procedência, a higiene e a conservação antes do consumo."
			]) as Array

			var bad_icon: Texture2D = null
			for spoiled: FoodData in stall.unfit_foods:
				if spoiled != null and spoiled.item_name == food.item_name:
					bad_icon = spoiled.icon
					break

			_entries.append({
				"name": food.item_name,
				"category": str(stall_data[1]),
				"icon": food.icon,
				"spoiled_icon": bad_icon,
				"nutrition": str(details[0]),
				"care": str(details[1])
			})


func _build_interface() -> void:
	_screen_root = Control.new()
	_screen_root.name = "PauseGlossaryRoot"
	_screen_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_screen_root)
	_screen_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Livro: fica imediatamente à direita da mochila (HUD central).
	_book_button = _button("", _open_glossary, false)
	_book_button.name = "GlossaryBookButton"
	_book_button.tooltip_text = "Abrir glossário de alimentos"
	_book_button.custom_minimum_size = Vector2(62.0, 62.0)
	_apply_hud_button_style(_book_button)
	_screen_root.add_child(_book_button)
	_book_button.anchor_left = 0.5
	_book_button.anchor_right = 0.5
	_book_button.offset_left = 90.0
	_book_button.offset_right = 164.0
	_book_button.offset_top = 11.5
	_book_button.offset_bottom = 64.0
	if ResourceLoader.exists(BOOK_ICON_PATH):
		_book_button.icon = load(BOOK_ICON_PATH) as Texture2D
		_book_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_book_button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	else:
		_book_button.text = "L"

	# Pausa: à esquerda do bloco do cronômetro, canto superior direito.
	_pause_button = _button("", _open_pause, false)
	_pause_button.name = "PauseButton"
	_pause_button.tooltip_text = "Pausar jogo (Esc)"
	_pause_button.custom_minimum_size = Vector2(60.0, 60.0)
	_apply_hud_button_style(_pause_button)
	_pause_button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_screen_root.add_child(_pause_button)
	_pause_button.anchor_left = 1.0
	_pause_button.anchor_right = 1.0
	_pause_button.offset_left = -270.0
	_pause_button.offset_right = -260.0
	_pause_button.offset_top = 50.0
	_pause_button.offset_bottom = 64.0
	if ResourceLoader.exists(PAUSE_ICON_PATH):
		_pause_button.icon = load(PAUSE_ICON_PATH) as Texture2D
		_pause_button.expand_icon = true
		_pause_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_pause_button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	else:
		_pause_button.text = ""

	_overlay = Control.new()
	_overlay.name = "PauseOverlay"
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_screen_root.add_child(_overlay)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var dark := ColorRect.new()
	dark.color = Color(0.02, 0.06, 0.04, 0.82)
	dark.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay.add_child(dark)
	dark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_pause_panel = _panel()
	_pause_panel.name = "PausePanel"
	center.add_child(_pause_panel)
	_build_pause_panel()

	_glossary_panel = _panel()
	_glossary_panel.name = "GlossaryPanel"
	center.add_child(_glossary_panel)
	_build_glossary_panel()

	_confirm_panel = _panel()
	_confirm_panel.name = "ConfirmPanel"
	center.add_child(_confirm_panel)
	_build_confirm_panel()

	_overlay.hide()
	_pause_panel.hide()
	_glossary_panel.hide()
	_confirm_panel.hide()

func _apply_hud_button_style(button: Button) -> void:
	button.add_theme_stylebox_override(
		"normal",
		_style(COLOR_BUTTON_GOLD, COLOR_BUTTON_BORDER, 3)
	)

	button.add_theme_stylebox_override(
		"hover",
		_style(COLOR_BUTTON_HOVER, COLOR_BUTTON_BORDER, 3)
	)

	button.add_theme_stylebox_override(
		"pressed",
		_style(COLOR_BUTTON_PRESSED, COLOR_BUTTON_BORDER, 3)
	)

	button.add_theme_stylebox_override(
		"focus",
		_style(COLOR_BUTTON_HOVER, COLOR_BUTTON_BORDER, 3)
	)

func _build_pause_panel() -> void:
	var box := _panel_contents(_pause_panel)
	box.add_child(_label("JOGO PAUSADO", 29, COLOR_TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	box.add_child(_label("O tempo e os clientes estão parados.", 16, COLOR_MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	_add_spacer(box, 10.0)
	box.add_child(_button("CONTINUAR", _resume_game))
	box.add_child(_button("REINICIAR MISSÃO", func() -> void: _open_confirmation("restart")))
	box.add_child(_button("VOLTAR AO MENU", func() -> void: _open_confirmation("menu")))


func _build_glossary_panel() -> void:
	var box := _panel_contents(_glossary_panel)
	box.add_child(_label("GLOSSÁRIO DE ALIMENTOS", 30, COLOR_TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	box.add_child(_label(
		"Conheça os %d alimentos e compare suas condições no jogo." % _entries.size(),
		25, COLOR_MUTED, HORIZONTAL_ALIGNMENT_CENTER
	))

	var filters := HBoxContainer.new()
	filters.add_theme_constant_override("separation", 9)
	box.add_child(filters)

	_category_filter = OptionButton.new()
	_category_filter.custom_minimum_size.x = 206.0
	_category_filter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_category_filter.add_theme_font_size_override("font_size", 22)
	if _font != null:
		_category_filter.add_theme_font_size_override("font_size", 22)
		_category_filter.add_theme_font_override("font", _font)
	_for_each_category(_category_filter)
	_category_filter.item_selected.connect(_on_filters_changed)
	filters.add_child(_category_filter)
	var popup := _category_filter.get_popup()
	if popup != null:
		popup.add_theme_font_size_override("font_size", 22)
		if _font != null:
			popup.add_theme_font_override("font", _font)

	_search_input = LineEdit.new()
	_search_input.placeholder_text = "Buscar alimento..."
	_search_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search_input.add_theme_font_size_override("font_size", 22)
	if _font != null:
		_search_input.add_theme_font_override("font", _font)
	_search_input.text_changed.connect(_on_search_changed)
	filters.add_child(_search_input)

	var content := HBoxContainer.new()
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 14)
	box.add_child(content)

	_foods_list = ItemList.new()
	_foods_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_foods_list.custom_minimum_size = Vector2(260.0, 290.0)
	_foods_list.fixed_icon_size = Vector2i(32, 32)
	_foods_list.add_theme_font_size_override("font_size", 25)
	_foods_list.item_selected.connect(_on_food_selected)
	content.add_child(_foods_list)

	var detail := PanelContainer.new()
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail.add_theme_stylebox_override("panel", _style(COLOR_PANEL_ALT, Color("#5A785F"), 1))
	content.add_child(detail)

	var detail_margin := MarginContainer.new()
	_set_margins(detail_margin, 12)
	detail.add_child(detail_margin)

	var detail_box := VBoxContainer.new()
	detail_box.add_theme_constant_override("separation", 7)
	detail_margin.add_child(detail_box)

	_food_title = _label("Selecione um alimento", 25, COLOR_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	detail_box.add_child(_food_title)
	_food_group = _label("", 25, COLOR_MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	detail_box.add_child(_food_group)

	var comparisons := HBoxContainer.new()
	comparisons.alignment = BoxContainer.ALIGNMENT_CENTER
	comparisons.add_theme_constant_override("separation", 24)
	detail_box.add_child(comparisons)

	var proper_box := VBoxContainer.new()
	proper_box.add_child(_label("PRÓPRIO (JOGO)", 20, COLOR_TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	_food_icon = _food_image()
	proper_box.add_child(_food_icon)
	comparisons.add_child(proper_box)

	var spoiled_box := VBoxContainer.new()
	spoiled_box.add_child(_label("IMPRÓPRIO (JOGO)", 16, Color("#F3B7A7"), HORIZONTAL_ALIGNMENT_CENTER))
	_spoiled_icon = _food_image()
	spoiled_box.add_child(_spoiled_icon)
	comparisons.add_child(spoiled_box)

	_food_description = _label("", 25, COLOR_MUTED)
	detail_box.add_child(_food_description)
	_food_care = _label("", 25, COLOR_MUTED)
	detail_box.add_child(_food_care)

	var note := _label(
		"Atenção: o aspecto visual sozinho não garante que um alimento seja seguro. "
		+ "O glossário usa exemplos ilustrativos do jogo.", 20, Color("#E8D1A5")
	)
	detail_box.add_child(note)
	_add_spacer(box, 4.0)
	box.add_child(_button("FECHAR GLOSSÁRIO", _resume_game))


func _build_confirm_panel() -> void:
	var box := _panel_contents(_confirm_panel)
	box.add_child(_label("CONFIRMAR AÇÃO", 25, COLOR_TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	box.add_child(_label("O progresso desta partida será perdido.", 20, COLOR_MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	_add_spacer(box, 10)
	box.add_child(_button("CANCELAR", _show_pause_panel))
	box.add_child(_button("SIM, CONTINUAR", _execute_confirmed_action))


func _for_each_category(filter_button: OptionButton) -> void:
	for category: String in CATEGORIES:
		filter_button.add_item(category)
	filter_button.select(0)


func _panel() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.add_theme_stylebox_override("panel", _style(COLOR_PANEL, COLOR_BORDER, 2))
	return panel


func _panel_contents(panel: PanelContainer) -> VBoxContainer:
	var margin := MarginContainer.new()
	_set_margins(margin, 20)
	panel.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	margin.add_child(box)
	return box


func _set_margins(margin: MarginContainer, px: int) -> void:
	for side: String in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
		margin.add_theme_constant_override(side, px)


func _label(text_value: String, font_size: int, color: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	label.text = text_value
	label.horizontal_alignment = align
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	if _font != null:
		label.add_theme_font_override("font", _font)
	return label


func _button(text_value: String, callback: Callable, wide: bool = true) -> Button:
	var button := Button.new()
	button.text = text_value
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(0.0, 50.0)
	if wide:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 25)
	if _font != null:
		button.add_theme_font_override("font", _font)
	button.add_theme_color_override("font_color", COLOR_TEXT)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	button.add_theme_stylebox_override("normal", _style(Color("513900ff"), COLOR_BORDER, 2))
	button.add_theme_stylebox_override("hover", _style(Color("#654B35"), Color("#F2CF91"), 2))
	button.add_theme_stylebox_override("pressed", _style(Color("#30251D"), COLOR_BORDER, 2))
	button.pressed.connect(_play_pause_glossary_click)
	button.pressed.connect(callback)
	return button


func _style(background: Color, border: Color, width: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(5)
	return style


func _food_image() -> TextureRect:
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(84.0, 82.0)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon


func _add_spacer(parent: Control, height: float) -> void:
	var spacer := Control.new()
	spacer.custom_minimum_size.y = height
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(spacer)


# =========================================================
# BARRA DE ROLAGEM DO GLOSSARIO — MOBILE
# =========================================================

func _setup_glossary_scrollbar() -> void:
	if not is_instance_valid(_foods_list):
		return

	var v_scroll: VScrollBar = _foods_list.get_v_scroll_bar()
	if v_scroll == null:
		return

	# Largura e area de toque maiores.
	v_scroll.custom_minimum_size.x = 30.0

	# Fundo da barra.
	var track := StyleBoxFlat.new()
	track.bg_color = Color("#203129")
	track.set_corner_radius_all(5)
	track.content_margin_left = 15.0
	track.content_margin_right = 15.0

	# Pegador: largura maior e altura minima mais confortavel.
	var grabber := StyleBoxFlat.new()
	grabber.bg_color = Color("#B28B55")
	grabber.set_corner_radius_all(5)
	grabber.content_margin_left = 15.0
	grabber.content_margin_right = 15.0
	grabber.content_margin_top = 35.0
	grabber.content_margin_bottom = 35.0

	# Estado ao passar o mouse.
	var hover: StyleBoxFlat = grabber.duplicate() as StyleBoxFlat
	hover.bg_color = Color("#D0A66A")

	# Estado ao arrastar.
	var pressed: StyleBoxFlat = grabber.duplicate() as StyleBoxFlat
	pressed.bg_color = Color("#F0C788")

	v_scroll.add_theme_stylebox_override("scroll", track)
	v_scroll.add_theme_stylebox_override("grabber", grabber)
	v_scroll.add_theme_stylebox_override("grabber_highlight", hover)
	v_scroll.add_theme_stylebox_override("grabber_pressed", pressed)

func _update_responsive_layout() -> void:
	if _pause_panel == null or _glossary_panel == null or _confirm_panel == null:
		return
	var vp: Vector2 = get_viewport().get_visible_rect().size
	_pause_panel.custom_minimum_size = Vector2(minf(420.0, vp.x - 36.0), 0.0)
	_confirm_panel.custom_minimum_size = Vector2(minf(440.0, vp.x - 36.0), 0.0)
	_glossary_panel.custom_minimum_size = Vector2(
		minf(1000.0, vp.x - 36.0), minf(590.0, vp.y - 36.0)
	)
	if _foods_list != null:
		_foods_list.custom_minimum_size.x = clampf(vp.x * 0.22, 180.0, 280.0)


func _pause_and_show_overlay() -> void:
	_paused_here = true
	AudioManager.set_gameplay_audio_paused(true)
	get_tree().paused = true
	_overlay.show()
	_pause_button.hide()
	_book_button.hide()


func _open_pause() -> void:
	if _game_finished() or _paused_here or get_tree().paused:
		return
	_pause_and_show_overlay()
	_show_pause_panel()


func _open_glossary() -> void:
	# O glossário é independente do menu de pausa: abre direto pelo livro.
	if _game_finished() or _paused_here or get_tree().paused:
		return
	_pause_and_show_overlay()
	_pause_panel.hide()
	_glossary_panel.show()
	_confirm_panel.hide()
	_category_filter.select(0)
	_search_input.clear()
	_refresh_food_list()


func _resume_game() -> void:
	_search_input.release_focus()
	_overlay.hide()
	_paused_here = false

	get_tree().paused = false
	AudioManager.set_gameplay_audio_paused(false)

	# O livro permanece disponível durante a barraca.
	_book_button.visible = not _game_finished()

	# A pausa só aparece quando a barraca estiver fechada.
	_pause_button.visible = (
		not _game_finished()
		and not _stall_is_open()
	)
	
func _stall_is_open() -> bool:
	if not is_instance_valid(_game):
		return false

	var stall: Node = _game.get_node_or_null("StallMenu")

	if stall == null:
		return false

	return bool(stall.get("is_open"))


func _show_pause_panel() -> void:
	_pause_panel.show()
	_glossary_panel.hide()
	_confirm_panel.hide()


func _on_filters_changed(_index: int) -> void:
	_play_pause_glossary_click()
	_refresh_food_list()


func _on_search_changed(_search_text: String) -> void:
	_refresh_food_list()


func _refresh_food_list() -> void:
	_visible_entry_indices.clear()
	_foods_list.clear()
	var category: String = CATEGORIES[_category_filter.selected]
	var query: String = _search_input.text.strip_edges().to_lower()

	for i in range(_entries.size()):
		var item: Dictionary = _entries[i]
		if category != CATEGORY_ALL and str(item["category"]) != category:
			continue
		if not query.is_empty() and not str(item["name"]).to_lower().contains(query):
			continue
		_visible_entry_indices.append(i)
		_foods_list.add_item(str(item["name"]), item["icon"] as Texture2D)

	if not _visible_entry_indices.is_empty():
		_foods_list.select(0)
		_show_food_detail(0)
	else:
		_food_title.text = "Nenhum alimento encontrado"
		_food_group.text = ""
		_food_icon.texture = null
		_spoiled_icon.texture = null
		_food_description.text = ""
		_food_care.text = ""


func _on_food_selected(index: int) -> void:
	_play_pause_glossary_click()
	_show_food_detail(index)


func _show_food_detail(visible_index: int) -> void:
	if visible_index < 0 or visible_index >= _visible_entry_indices.size():
		return
	var item: Dictionary = _entries[_visible_entry_indices[visible_index]]
	_food_title.text = str(item["name"])
	_food_group.text = str(item["category"])
	_food_icon.texture = item["icon"] as Texture2D
	_spoiled_icon.texture = item["spoiled_icon"] as Texture2D
	_food_description.text = "Nutrição: " + str(item["nutrition"])
	_food_care.text = "Cuidado: " + str(item["care"])


func _open_confirmation(action: String) -> void:
	_confirm_action = action
	_pause_panel.hide()
	_glossary_panel.hide()
	_confirm_panel.show()


func _execute_confirmed_action() -> void:
	var action: String = _confirm_action
	_overlay.hide()
	_paused_here = false
	get_tree().paused = false
	AudioManager.set_gameplay_audio_paused(false)
	if action == "restart":
		var reload_result: Error = get_tree().reload_current_scene()
		if reload_result != OK:
			push_error("Falha ao reiniciar a missão.")
	elif action == "menu":
		# Evita que música/ambiente da partida continue no menu.
		if has_node("/root/AudioManager"):
			get_node("/root/AudioManager").call("stop_music")
			get_node("/root/AudioManager").call("stop_ambience")
		var change_result: Error = get_tree().change_scene_to_file(MAIN_MENU_PATH)
		if change_result != OK:
			push_error("Falha ao abrir o menu principal.")


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel") or event.is_echo():
		return
	if _paused_here:
		# Esc fecha o glossário direto; na confirmação, retorna à pausa.
		if _confirm_panel.visible:
			_show_pause_panel()
		else:
			_resume_game()
		get_viewport().set_input_as_handled()
		return

	# Se a barraca estiver aberta, Esc continua fechando a barraca.
	if is_instance_valid(_game):
		var stall: Node = _game.get_node_or_null("StallMenu")
		if stall != null and bool(stall.get("is_open")):
			return
	if not _game_finished():
		_open_pause()
		get_viewport().set_input_as_handled()


# Efeito de clique para navegação, pausa e glossário.
func _play_pause_glossary_click() -> void:
	AudioManager.play_sfx("ui_click", -4.0)
