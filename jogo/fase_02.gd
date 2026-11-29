extends Node2D

@onready var camera = $cerveja/Camera2D
@onready var cerveja = $cerveja
@onready var amora = $amora
@onready var dialogo = $dialogo
@onready var peixe = $Peixe

var conversou_com_amora: bool = false

func _ready() -> void:
	camera.limit_left = 2
	camera.limit_top = 0
	camera.limit_right = 1010
	camera.limit_bottom = 560

	# A comida fica escondida até Amora explicar onde procurar.
	cerveja.set_meta("busca_liberada", false)
	peixe.remove_from_group("peixe")
	amora.interacao_solicitada.connect(_on_amora_interacao_solicitada)
	dialogo.dialogo_finalizado.connect(_on_dialogo_finalizado)
	cerveja.busca_sem_resultado.connect(_on_busca_sem_resultado)
	cerveja._mostrar_objetivo("Converse com a Amora perto da entrada do parque.")

func _on_amora_interacao_solicitada() -> void:
	if dialogo.dialogo_ativo or cerveja.buscando or cerveja.comendo or cerveja.morto or cerveja.venceu:
		return

	var conversa: Array[Dictionary] = []
	if not conversou_com_amora:
		conversa = [
			{"nome": "Gata desconhecida", "texto": "Você não é daqui, né? Está andando feito um humano perdido.", "retrato": preload("res://assets/retratos/amora/normal.png")},
			{"nome": "Cerveja", "texto": "Perdido? Meu nome é Cerveja. Estou procurando comida, só isso.", "retrato": preload("res://assets/retratos/cerveja/01_neutro.png")},
			{"nome": "Amora", "texto": "Sou Amora. Aqui tem comida, mas é preciso saber onde pisar.", "retrato": preload("res://assets/retratos/amora/normal.png")},
			{"nome": "Cerveja", "texto": "E o que poderia me impedir de conseguir um peixe?", "retrato": preload("res://assets/retratos/cerveja/06_pensativo.png")},
			{"nome": "Amora", "texto": "Os cachorros que rondam o parque. Observe o caminho e espere que passem antes de correr.", "retrato": preload("res://assets/retratos/amora/normal.png")},
			{"nome": "Amora", "texto": "Siga ao norte até a fonte e depois procure por cestas de pequenique ao oeste.", "retrato": preload("res://assets/retratos/amora/normal.png")},
			{"nome": "Cerveja", "texto": "Cachorros... ótimo. Vou mostrar que um gato sabe se virar.", "retrato": preload("res://assets/retratos/cerveja/06_pensativo.png")},
			{"nome": "Amora", "texto": "Ser esperto também é saber a hora de não correr riscos. Boa sorte, Cerveja.", "retrato": preload("res://assets/retratos/amora/normal.png")}
		]
	else:
		conversa = [
			{"nome": "Amora", "texto": "Vá até a fonte, ao norte. Procure as cestas de piquenique a oeste dela. Fique de olho nos cachorros!", "retrato": preload("res://assets/retratos/amora/normal.png")}
		]
	iniciar_conversa(conversa)

func iniciar_conversa(conversa: Array[Dictionary]) -> void:
	if dialogo.dialogo_ativo or conversa.is_empty():
		return

	# Bloqueia movimento, busca e contagem de fome durante as falas.
	cerveja.set_meta("em_dialogo", true)
	cerveja.velocity = Vector2.ZERO
	cerveja.set_physics_process(false)
	cerveja.fazendo_ocioso = false
	cerveja.tempo_parado = 0.0
	cerveja._tocar("idle")
	amora.definir_conversando(true)
	dialogo.iniciar_dialogo(conversa)

func _on_dialogo_finalizado() -> void:
	if not conversou_com_amora:
		conversou_com_amora = true
		cerveja.set_meta("busca_liberada", true)
		if is_instance_valid(peixe) and not peixe.is_in_group("peixe"):
			peixe.add_to_group("peixe")
		cerveja._mostrar_objetivo("Procure as cestas de piquenique a oeste da fonte e evite os cachorros.")

	cerveja.velocity = Vector2.ZERO
	cerveja.set_meta("em_dialogo", false)
	cerveja.set_physics_process(true)
	amora.definir_conversando(false)

func _on_busca_sem_resultado() -> void:
	if not conversou_com_amora:
		cerveja._mostrar_mensagem("Melhor conversar com a Amora primeiro.")
		cerveja._mostrar_objetivo("Converse com a Amora perto da entrada do parque.", false)
	else:
		cerveja._mostrar_objetivo("Procure as cestas de piquenique a oeste da fonte e evite os cachorros.", false)
