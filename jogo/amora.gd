extends CharacterBody2D

signal interacao_solicitada

@onready var area_interacao: Area2D = $areaInteracao
@onready var aviso_interacao: Label = $AvisoInteracao
@onready var anim: AnimatedSprite2D = $AnimatedSprite2D

var jogador_perto: bool = false
var jogador: CharacterBody2D
var conversando: bool = false

func _ready() -> void:
	aviso_interacao.hide()
	area_interacao.body_entered.connect(_ao_entrar_na_area)
	area_interacao.body_exited.connect(_ao_sair_da_area)
	anim.play("idle")

func _unhandled_input(event: InputEvent) -> void:
	if not jogador_perto or not is_instance_valid(jogador) or conversando:
		return
	if event.is_action_pressed("interagir") and not event.is_echo():
		if not jogador.get_meta("em_dialogo", false):
			interacao_solicitada.emit()
			get_viewport().set_input_as_handled()

func _ao_entrar_na_area(body: Node2D) -> void:
	if body.is_in_group("jogador") and body is CharacterBody2D:
		jogador = body as CharacterBody2D
		jogador_perto = true
		jogador.set_meta("npc_proximo", true)
		aviso_interacao.visible = not conversando

func _ao_sair_da_area(body: Node2D) -> void:
	if body == jogador:
		jogador_perto = false
		jogador.set_meta("npc_proximo", false)
		jogador = null
		aviso_interacao.hide()

func definir_conversando(ativo: bool) -> void:
	conversando = ativo
	aviso_interacao.visible = jogador_perto and not conversando

# Usa o sprite frontal da própria Amora como retrato provisório.
func obter_retrato() -> Texture2D:
	return anim.sprite_frames.get_frame_texture("idle", 0)
