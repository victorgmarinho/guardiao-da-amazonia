extends Node2D

@export var altura_flutuacao := 3.0
@export var velocidade_flutuacao := 1.5

var posicao_inicial: Vector2
var tempo := 0.0

func _ready():
	posicao_inicial = position

func _process(delta):
	tempo += delta

	var flutuacao = sin(tempo * velocidade_flutuacao)

	position.y = posicao_inicial.y + flutuacao * altura_flutuacao
