extends StaticBody2D

@onready var message_label: Label = $MessageLabel


func interact(_player: Node) -> void:
	message_label.text = "Bem-vindo à barraca!"

	await get_tree().create_timer(2.0).timeout

	message_label.text = ""
