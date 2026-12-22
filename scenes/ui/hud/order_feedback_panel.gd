extends Control

@export var tex_correto: Texture2D
@export var tex_errado: Texture2D

@onready var fundo = $Fundo
@onready var texto = $Texto

func exibir_resultado(correto: bool):
	show()
	if correto:
		fundo.texture = tex_correto
		texto.text = "Pedido correto!"
		# Opcional: ajustar a cor do texto para combinar
		texto.add_theme_color_override("font_color", Color(0.8, 0.9, 0.2)) 
	else:
		fundo.texture = tex_errado
		texto.text = "Pedido errado!"
		texto.add_theme_color_override("font_color", Color(1, 0.4, 0.4))
