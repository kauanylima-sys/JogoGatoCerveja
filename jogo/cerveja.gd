extends CharacterBody2D

signal busca_sem_resultado

const VELOCIDADE_ANDAR = 80.0
const VELOCIDADE_CORRER = 160.0
const VIDA_MAXIMA = 3
const ACELERACAO = 900.0
const FRICCAO = 1200.0
const TEMPO_PARA_PISCAR = 4.0
const TEMPO_PARA_ACHAR_PEIXE = 60.0
const TEMPO_AVISO = 10.
const RAIO_BUSCA = 40.0
const FATOR_TAMANHO = 0.5
const ZOOM_CAMERA = Vector2(3.5, 3.5)
const AJUSTE_VERTICAL = 0.52
const AJUSTE_HORIZONTAL = 1.0
const FATOR_PASSO_WALK = 0.5
const FATOR_PASSO_RUN = 0.8
const FPS_WALK_MIN = 10.0
const FPS_WALK_MAX = 24.0
const FPS_RUN_MIN = 14.0
const FPS_RUN_MAX = 30.0
const REMOVER_QUADROS_REPETIDOS = true
const DEBUG_ANIMACAO = false
const ESTABILIZAR_QUADROS = false
const COR_CORACAO_CHEIO = Color(0.91, 0.31, 0.38)
const COR_CORACAO_VAZIO = Color(0.3, 0.22, 0.36)
const COR_CORACAO_CONTORNO = Color(0.09, 0.05, 0.12)
const COR_CORACAO_BRILHO = Color(1.0, 0.68, 0.72)
const COR_PAINEL_FUNDO = Color(0.15, 0.1, 0.19, 0.92)
const COR_PAINEL_BORDA = Color(0.85, 0.5, 0.55)
const LARGURA_CORACAO = 39.0
const ALTURA_CORACAO = 36.0
const CENA_VITORIA = "res://vitoria.tscn"
const PASTA_COMER = "res://cat_eating/frames/eat_once_%02d.png"
const DURACOES_COMER = [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 2, 4]
const VELOCIDADE_COMER = 6.0
const AJUSTE_COMER = 1.0
const OFFSETS = {
	"eat": Vector2.ZERO,
}

const ESCALAS = {
	"idle": 0.3,
	"walk": 0.08,
	"run": 0.05,
	"blink": 0.3,
	"lick": 0.3,
	"walk_up": 0.3,
	"walk_down": 0.3,
	"eat": 0.3,
}

class CoracaoDesenho extends Control:
	const FORMA = [
		".XXX...XXX.",
		"XXXXX.XXXXX",
		"XXXXXXXXXXX",
		"XXXXXXXXXXX",
		"XXXXXXXXXXX",
		".XXXXXXXXX.",
		"..XXXXXXX..",
		"...XXXXX...",
		"....XXX....",
		".....X.....",
	]
	const BRILHOS = [Vector2i(1, 1), Vector2i(2, 1), Vector2i(1, 2)]

	var cor_cheio := Color(0.91, 0.31, 0.38)
	var cor_vazio := Color(0.3, 0.22, 0.36)
	var cor_contorno := Color(0.09, 0.05, 0.12)
	var cor_brilho := Color(1.0, 0.68, 0.72)
	var _pixel := 3.0
	var _linhas_cheias := 10
	var preenchimento := 1.0:
		set(valor):
			preenchimento = clamp(valor, 0.0, 1.0)
			var linhas = int(ceil(preenchimento * FORMA.size()))
			if linhas != _linhas_cheias:
				_linhas_cheias = linhas
				queue_redraw()

	func _init(largura: float, altura: float):
		custom_minimum_size = Vector2(largura, altura)
		size = Vector2(largura, altura)
		_pixel = max(1.0, floor(min(largura / 13.0, altura / 12.0)))

	func _tem(x: int, y: int) -> bool:
		if y < 0 or y >= FORMA.size() or x < 0 or x >= FORMA[0].length():
			return false
		return FORMA[y].substr(x, 1) == "X"

	func _quadrado(x: int, y: int, desloc: Vector2, cor: Color):
		draw_rect(Rect2(desloc + Vector2(x + 1, y + 1) * _pixel, Vector2(_pixel, _pixel)), cor)

	func _draw():
		var largura_forma = FORMA[0].length()
		var altura_forma = FORMA.size()
		var desloc = Vector2(
			(size.x - (largura_forma + 2) * _pixel) / 2.0,
			(size.y - (altura_forma + 2) * _pixel) / 2.0
		).floor()
		var primeira_cheia = altura_forma - _linhas_cheias

		for y in range(-1, altura_forma + 1):
			for x in range(-1, largura_forma + 1):
				if _tem(x, y):
					continue
				if _tem(x - 1, y) or _tem(x + 1, y) or _tem(x, y - 1) or _tem(x, y + 1):
					_quadrado(x, y, desloc, cor_contorno)

		for y in altura_forma:
			for x in largura_forma:
				if _tem(x, y):
					_quadrado(x, y, desloc, cor_cheio if y >= primeira_cheia else cor_vazio)

		for pos in BRILHOS:
			if pos.y >= primeira_cheia:
				_quadrado(pos.x, pos.y, desloc, cor_brilho)

@onready var anim = $AnimatedSprite2D

const ROSA_DOS_VENTOS = ["L", "SE", "S", "SO", "O", "NO", "N", "NE"]

var direcao_atual = "S"
var tempo_parado = 0.0
var fazendo_ocioso = false
var morto = false
var venceu = false
var buscando = false
var comendo = false
var vida = VIDA_MAXIMA
var tempo_restante = TEMPO_PARA_ACHAR_PEIXE
var posicao_inicial = Vector2.ZERO
var avisando = false
var tween_aviso: Tween
var escalas_auto = {}
var painel_mensagem: PanelContainer
var offsets_quadros = {}
var rotulo_mensagem: Label
var tween_mensagem: Tween
var caixa_vidas: HBoxContainer
var coracoes: Array = []
var painel_objetivo: PanelContainer
var titulo_objetivo: Label
var rotulo_objetivo: Label
var tween_objetivo: Tween
var tween_busca: Tween
var protegido_ate_ms: int = 0

func _ready():
	add_to_group("jogador")
	anim.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	posicao_inicial = global_position
	_criar_acao("norte", [KEY_W, KEY_UP])
	_criar_acao("sul", [KEY_S, KEY_DOWN])
	_criar_acao("oeste", [KEY_A, KEY_LEFT])
	_criar_acao("leste", [KEY_D, KEY_RIGHT])
	_criar_acao("correr", [KEY_SHIFT])
	_criar_acao("procurar", [KEY_E])
	_adicionar_animacao_comer()

	for nome in ["blink", "lick", "eat"]:
		if anim.sprite_frames.has_animation(nome):
			anim.sprite_frames.set_animation_loop(nome, false)

	for nome in ["idle", "walk", "run", "walk_up", "walk_down"]:
		if anim.sprite_frames.has_animation(nome):
			anim.sprite_frames.set_animation_loop(nome, true)

	if REMOVER_QUADROS_REPETIDOS:
		for nome in ["walk", "run", "walk_up", "walk_down"]:
			_remover_quadros_repetidos(nome)

	anim.animation_finished.connect(_ao_terminar_animacao)
	_ajustar_escalas_verticais()
	_ajustar_escala_comer()
	_ajustar_escalas_horizontais()
	_ajustar_velocidade_andar()
	if ESTABILIZAR_QUADROS:
		_estabilizar_quadros()
	anim.frame_changed.connect(_ao_mudar_quadro)
	_configurar_camera()
	_criar_mensagem()
	_criar_vidas()
	_tocar("idle")

func _criar_mensagem():
	var camada = CanvasLayer.new()
	camada.layer = 20
	add_child(camada)

	var raiz = Control.new()
	raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	camada.add_child(raiz)

	var estilo_objetivo = StyleBoxFlat.new()
	estilo_objetivo.bg_color = Color(0.16078432, 0.1254902, 0.20784314, 1)
	estilo_objetivo.border_width_left = 2
	estilo_objetivo.border_width_top = 2
	estilo_objetivo.border_width_right = 2
	estilo_objetivo.border_width_bottom = 2
	estilo_objetivo.border_color = Color(0.7137255, 0.48235294, 0.5686275, 1)
	estilo_objetivo.corner_radius_top_left = 0
	estilo_objetivo.corner_radius_top_right = 0
	estilo_objetivo.corner_radius_bottom_right = 0
	estilo_objetivo.corner_radius_bottom_left = 0
	estilo_objetivo.content_margin_left = 10
	estilo_objetivo.content_margin_top = 6
	estilo_objetivo.content_margin_right = 10
	estilo_objetivo.content_margin_bottom = 6

	painel_objetivo = PanelContainer.new()
	painel_objetivo.anchor_left = 0.5
	painel_objetivo.anchor_right = 0.5
	painel_objetivo.offset_left = -200
	painel_objetivo.offset_right = 200
	painel_objetivo.offset_top = 10
	painel_objetivo.offset_bottom = 84
	painel_objetivo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	painel_objetivo.add_theme_stylebox_override("panel", estilo_objetivo)
	painel_objetivo.modulate.a = 0.0
	raiz.add_child(painel_objetivo)

	var caixa_objetivo = VBoxContainer.new()
	caixa_objetivo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caixa_objetivo.add_theme_constant_override("separation", 2)
	painel_objetivo.add_child(caixa_objetivo)

	titulo_objetivo = Label.new()
	titulo_objetivo.text = "MISSÃO ATUAL"
	titulo_objetivo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titulo_objetivo.add_theme_font_size_override("font_size", 13)
	titulo_objetivo.add_theme_color_override("font_color", Color(1, 0.8901961, 0.76862746, 1))
	titulo_objetivo.add_theme_color_override("font_outline_color", Color(0.05, 0.07, 0.05))
	titulo_objetivo.add_theme_constant_override("outline_size", 0)
	caixa_objetivo.add_child(titulo_objetivo)

	rotulo_objetivo = Label.new()
	rotulo_objetivo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rotulo_objetivo.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	rotulo_objetivo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rotulo_objetivo.add_theme_font_size_override("font_size", 17)
	rotulo_objetivo.add_theme_color_override("font_color", Color(0.9607843, 0.9019608, 0.8627451, 1))
	rotulo_objetivo.add_theme_color_override("font_outline_color", Color(0.05, 0.07, 0.05))
	rotulo_objetivo.add_theme_constant_override("outline_size", 0)
	caixa_objetivo.add_child(rotulo_objetivo)

	var estilo_mensagem = StyleBoxFlat.new()
	estilo_mensagem.bg_color = Color(0.16078432, 0.1254902, 0.20784314, 1)
	estilo_mensagem.border_width_left = 2
	estilo_mensagem.border_width_top = 2
	estilo_mensagem.border_width_right = 2
	estilo_mensagem.border_width_bottom = 2
	estilo_mensagem.border_color = Color(0.7137255, 0.48235294, 0.5686275, 1)
	estilo_mensagem.corner_radius_top_left = 0
	estilo_mensagem.corner_radius_top_right = 0
	estilo_mensagem.corner_radius_bottom_right = 0
	estilo_mensagem.corner_radius_bottom_left = 0
	estilo_mensagem.content_margin_left = 8
	estilo_mensagem.content_margin_top = 5
	estilo_mensagem.content_margin_right = 8
	estilo_mensagem.content_margin_bottom = 5

	painel_mensagem = PanelContainer.new()
	painel_mensagem.anchor_left = 0.5
	painel_mensagem.anchor_right = 0.5
	painel_mensagem.offset_left = -155
	painel_mensagem.offset_right = 155
	painel_mensagem.offset_top = 92
	painel_mensagem.offset_bottom = 124
	painel_mensagem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	painel_mensagem.add_theme_stylebox_override("panel", estilo_mensagem)
	painel_mensagem.modulate.a = 0.0
	raiz.add_child(painel_mensagem)

	rotulo_mensagem = Label.new()
	rotulo_mensagem.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rotulo_mensagem.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	rotulo_mensagem.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rotulo_mensagem.add_theme_font_size_override("font_size", 15)
	rotulo_mensagem.add_theme_color_override("font_color", Color(0.9607843, 0.9019608, 0.8627451, 1))
	rotulo_mensagem.add_theme_color_override("font_outline_color", Color(0.05, 0.07, 0.05))
	rotulo_mensagem.add_theme_constant_override("outline_size", 0)
	painel_mensagem.add_child(rotulo_mensagem)

func _mostrar_mensagem(texto: String, duracao: float = 3.0):
	print(texto)
	if rotulo_mensagem == null or painel_mensagem == null:
		return
	rotulo_mensagem.text = texto
	if tween_mensagem:
		tween_mensagem.kill()
	painel_mensagem.modulate.a = 1.0
	tween_mensagem = create_tween()
	tween_mensagem.tween_interval(duracao)
	tween_mensagem.tween_property(painel_mensagem, "modulate:a", 0.0, 0.4)

func _mostrar_objetivo(texto: String, destacar: bool = true):
	if rotulo_objetivo == null or painel_objetivo == null:
		return
	rotulo_objetivo.text = texto
	if tween_objetivo:
		tween_objetivo.kill()
	painel_objetivo.modulate.a = 1.0
	if destacar:
		tween_objetivo = create_tween()
		tween_objetivo.tween_property(painel_objetivo, "scale", Vector2(1.03, 1.03), 0.12)
		tween_objetivo.tween_property(painel_objetivo, "scale", Vector2.ONE, 0.16)
	else:
		painel_objetivo.scale = Vector2.ONE

func _criar_vidas():
	var camada = CanvasLayer.new()
	camada.layer = 50
	add_child(camada)

	var painel = PanelContainer.new()
	painel.position = Vector2(12, 12)
	var estilo = StyleBoxFlat.new()
	estilo.bg_color = COR_PAINEL_FUNDO
	estilo.border_color = COR_PAINEL_BORDA
	estilo.set_border_width_all(2)
	estilo.set_corner_radius_all(3)
	estilo.set_content_margin_all(8)
	painel.add_theme_stylebox_override("panel", estilo)
	camada.add_child(painel)

	caixa_vidas = HBoxContainer.new()
	caixa_vidas.add_theme_constant_override("separation", 4)
	painel.add_child(caixa_vidas)

	for i in VIDA_MAXIMA:
		var coracao = CoracaoDesenho.new(LARGURA_CORACAO, ALTURA_CORACAO)
		coracao.cor_cheio = COR_CORACAO_CHEIO
		coracao.cor_vazio = COR_CORACAO_VAZIO
		coracao.cor_contorno = COR_CORACAO_CONTORNO
		coracao.cor_brilho = COR_CORACAO_BRILHO
		caixa_vidas.add_child(coracao)
		coracoes.append(coracao)

	_atualizar_vidas()

func _atualizar_vidas():
	if caixa_vidas == null:
		return
	var fracao_tempo = clamp(tempo_restante / TEMPO_PARA_ACHAR_PEIXE, 0.0, 1.0)
	for i in coracoes.size():
		var preenchimento = 0.0
		if i < vida - 1:
			preenchimento = 1.0
		elif i == vida - 1:
			preenchimento = fracao_tempo
		coracoes[i].preenchimento = preenchimento

func _configurar_camera():
	var camera = get_viewport().get_camera_2d()
	if camera == null:
		camera = Camera2D.new()
		add_child(camera)
		camera.make_current()
	camera.zoom = ZOOM_CAMERA
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 8.0
	camera.process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS

func _physics_process(delta):
	if get_meta("em_dialogo", false):
		velocity = Vector2.ZERO
		move_and_slide()
		return

	if morto or venceu:
		velocity = Vector2.ZERO
		move_and_slide()
		return

	tempo_restante -= delta
	if tempo_restante <= 0.0:
		_perder_vida_por_tempo()
		return

	_atualizar_vidas()

	if tempo_restante <= TEMPO_AVISO and not avisando:
		_iniciar_aviso()

	if buscando or comendo:
		velocity = Vector2.ZERO
		move_and_slide()
		return

	if Input.is_action_just_pressed("procurar") and not get_meta("npc_proximo", false):
		_procurar()
		return

	var direcao = Input.get_vector("oeste", "leste", "norte", "sul")

	if direcao != Vector2.ZERO:
		tempo_parado = 0.0
		fazendo_ocioso = false

		direcao = direcao.normalized()
		direcao_atual = _nome_da_direcao(direcao)

		var correndo = Input.is_action_pressed("correr")
		var velocidade = VELOCIDADE_CORRER if correndo else VELOCIDADE_ANDAR
		velocity = velocity.move_toward(direcao * velocidade, ACELERACAO * delta)
		var ritmo = clamp(velocity.length() / velocidade, 0.4, 1.0)

		if abs(direcao.y) > 0.5:
			anim.flip_h = false
			_tocar("walk_up" if direcao.y < 0 else "walk_down")
			anim.speed_scale = (1.6 if correndo else 1.0) * ritmo
		else:
			if direcao.x != 0:
				anim.flip_h = direcao.x < 0
			_tocar("run" if correndo else "walk")
			anim.speed_scale = ritmo
	else:
		velocity = velocity.move_toward(Vector2.ZERO, FRICCAO * delta)
		if velocity.length() < 5.0:
			velocity = Vector2.ZERO
			_atualizar_parado(delta)
		else:
			anim.speed_scale = clamp(velocity.length() / VELOCIDADE_ANDAR, 0.4, 1.0)

	move_and_slide()

func comer(tipo: String):
	if morto or venceu:
		return
	if tipo == "peixe":
		tempo_restante = TEMPO_PARA_ACHAR_PEIXE
		_parar_aviso()
		vida = min(vida + 1, VIDA_MAXIMA)
		_atualizar_vidas()
		print("Nhac! Vida: ", vida)
		_comecar_a_comer()
		venceu = true
		if comendo:
			await anim.animation_finished
		_passar_de_fase()

func _comecar_a_comer():
	if not anim.sprite_frames.has_animation("eat"):
		fazendo_ocioso = true
		tempo_parado = 0.0
		velocity = Vector2.ZERO
		_tocar("lick")
		return
	comendo = true
	fazendo_ocioso = false
	tempo_parado = 0.0
	velocity = Vector2.ZERO
	anim.rotation_degrees = 0.0
	_tocar("eat")

func _procurar():
	buscando = true
	fazendo_ocioso = false
	tempo_parado = 0.0
	velocity = Vector2.ZERO
	_tocar("idle")

	var tween = create_tween()
	tween_busca = tween
	tween.tween_property(anim, "rotation_degrees", -8.0, 0.2)
	tween.tween_property(anim, "rotation_degrees", 8.0, 0.4)
	tween.tween_property(anim, "rotation_degrees", 0.0, 0.2)
	tween.set_loops(2)
	await tween.finished
	tween_busca = null

	anim.rotation_degrees = 0.0
	buscando = false

	if morto or venceu:
		return

	if not get_meta("busca_liberada", true):
		_mostrar_mensagem("Nada por aqui...")
		busca_sem_resultado.emit()
		return

	var peixe_achado = _peixe_ao_alcance()
	if peixe_achado != null:
		_mostrar_mensagem("Achou um peixe!")
		peixe_achado.remove_from_group("peixe")
		peixe_achado.queue_free()
		comer("peixe")
	else:
		_mostrar_mensagem("Nada por aqui...")
		busca_sem_resultado.emit()

func _peixe_ao_alcance() -> Node2D:
	var mais_proximo: Node2D = null
	var menor = RAIO_BUSCA
	for no in get_tree().get_nodes_in_group("peixe"):
		var peixe = no as Node2D
		if peixe == null:
			continue
		var distancia = global_position.distance_to(peixe.global_position)
		if distancia <= menor:
			menor = distancia
			mais_proximo = peixe
	return mais_proximo

func _passar_de_fase():
	venceu = true
	fazendo_ocioso = false
	_parar_aviso()
	print("Peixe achado! Próxima fase...")
	_tocar("lick")
	await get_tree().create_timer(1.5).timeout

	var caminho = _caminho_da_proxima_fase()
	if caminho == "":
		print("Vitoria!!")
		await _mostrar_banner_vitoria()
		get_tree().change_scene_to_file(CENA_VITORIA)
		return
	get_tree().change_scene_to_file(caminho)

func _mostrar_banner_vitoria():
	var camada = CanvasLayer.new()
	camada.layer = 100
	add_child(camada)

	var fundo = ColorRect.new()
	fundo.color = Color(0, 0, 0, 0.6)
	fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	fundo.modulate.a = 0.0
	camada.add_child(fundo)

	var centro = CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	camada.add_child(centro)

	var caixa = VBoxContainer.new()
	caixa.add_theme_constant_override("separation", 12)
	centro.add_child(caixa)

	var titulo = Label.new()
	titulo.text = "Missão cumprida!"
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titulo.add_theme_font_size_override("font_size", 48)
	titulo.add_theme_color_override("font_color", Color(1.0, 0.75, 0.3))
	titulo.add_theme_color_override("font_outline_color", Color.BLACK)
	titulo.add_theme_constant_override("outline_size", 8)
	titulo.modulate.a = 0.0
	caixa.add_child(titulo)

	var sub = Label.new()
	sub.text = "O gato achou o peixe e matou a fome."
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 22)
	sub.add_theme_color_override("font_outline_color", Color.BLACK)
	sub.add_theme_constant_override("outline_size", 6)
	sub.modulate.a = 0.0
	caixa.add_child(sub)

	var preto = ColorRect.new()
	preto.color = Color.BLACK
	preto.set_anchors_preset(Control.PRESET_FULL_RECT)
	preto.modulate.a = 0.0
	camada.add_child(preto)

	var tween = create_tween()
	tween.tween_property(fundo, "modulate:a", 1.0, 0.5)
	tween.tween_property(titulo, "modulate:a", 1.0, 0.6)
	tween.tween_property(sub, "modulate:a", 1.0, 0.6)
	tween.tween_interval(2.0)
	tween.tween_property(preto, "modulate:a", 1.0, 0.6)
	await tween.finished

func _caminho_da_proxima_fase() -> String:
	var atual = get_tree().current_scene.scene_file_path
	var nome = atual.get_file().get_basename()

	var partes = nome.rsplit("_", true, 1)
	if partes.size() < 2 or not partes[1].is_valid_int():
		return ""

	var numero = partes[1].to_int() + 1
	var digitos = partes[1].length()
	var proximo = "%s_%0*d" % [partes[0], digitos, numero]
	var caminho = atual.get_base_dir() + "/" + proximo + ".tscn"

	if ResourceLoader.exists(caminho):
		return caminho
	return ""

func _iniciar_aviso():
	avisando = true
	tween_aviso = create_tween().set_loops()
	tween_aviso.tween_property(anim, "modulate", Color(1, 0.4, 0.4), 0.3)
	tween_aviso.tween_property(anim, "modulate", Color.WHITE, 0.3)

func _parar_aviso():
	avisando = false
	if tween_aviso:
		tween_aviso.kill()
	anim.modulate = Color.WHITE

func invulneravel_a_cachorros() -> bool:
	return Time.get_ticks_msec() < protegido_ate_ms

func receber_dano_cachorro() -> void:
	if morto or venceu or comendo or get_meta("em_dialogo", false) or invulneravel_a_cachorros():
		return
	protegido_ate_ms = Time.get_ticks_msec() + 2500
	# Cancela a busca pendente para não encontrar o peixe depois do ataque.
	if tween_busca and tween_busca.is_valid():
		tween_busca.kill()
	tween_busca = null
	buscando = false
	anim.rotation_degrees = 0.0
	velocity = Vector2.ZERO
	_mostrar_mensagem("O cachorro te alcançou! Vida: %d/%d" % [maxi(vida - 1, 0), VIDA_MAXIMA], 3.0)
	_perder_vida_por_tempo(true)

func _perder_vida_por_tempo(por_cachorro: bool = false):
	vida -= 1
	_atualizar_vidas()
	_parar_aviso()
	print("Cachorro! Vida: " if por_cachorro else "Tempo esgotado! Vida: ", vida)

	if vida <= 0:
		morto = true
		print("Game over! Recomeçando...")
		await get_tree().create_timer(1.0).timeout
		get_tree().reload_current_scene()
		return

	global_position = posicao_inicial
	velocity = Vector2.ZERO
	tempo_restante = TEMPO_PARA_ACHAR_PEIXE
	tempo_parado = 0.0
	fazendo_ocioso = false
	comendo = false
	_tocar("idle")

func _atualizar_parado(delta):
	if fazendo_ocioso:
		return

	tempo_parado += delta

	if tempo_parado >= TEMPO_PARA_PISCAR and anim.animation == "idle":
		fazendo_ocioso = true
		_tocar("blink")
	elif anim.animation != "idle":
		_tocar("idle")

func _ao_terminar_animacao():
	if anim.animation == "eat":
		comendo = false
		if venceu or morto:
			return
		fazendo_ocioso = false
		tempo_parado = 0.0
		_tocar("idle")
		return

	if venceu or morto:
		return
	if anim.animation == "blink":
		_tocar("lick")
	elif anim.animation == "lick":
		fazendo_ocioso = false
		tempo_parado = 0.0
		_tocar("idle")

func _nome_da_direcao(direcao: Vector2) -> String:
	var indice = int(round(direcao.angle() / (PI / 4.0)))
	return ROSA_DOS_VENTOS[posmod(indice, 8)]

func _criar_acao(nome: String, teclas: Array):
	if not InputMap.has_action(nome):
		InputMap.add_action(nome)
	for tecla in teclas:
		var evento = InputEventKey.new()
		evento.physical_keycode = tecla
		InputMap.action_add_event(nome, evento)

func _largura_visivel(nome: String) -> float:
	if not anim.sprite_frames.has_animation(nome):
		return 0.0
	var textura = anim.sprite_frames.get_frame_texture(nome, 0)
	if textura == null:
		return 0.0
	var imagem = textura.get_image()
	if imagem == null:
		return 0.0
	return float(imagem.get_used_rect().size.x)

func _altura_visivel(nome: String) -> float:
	if not anim.sprite_frames.has_animation(nome):
		return 0.0
	var textura = anim.sprite_frames.get_frame_texture(nome, 0)
	if textura == null:
		return 0.0
	var imagem = textura.get_image()
	if imagem == null:
		return 0.0
	return float(imagem.get_used_rect().size.y)

func _ajustar_escalas_verticais():
	var largura_ref = _largura_visivel("idle")
	var largura_cima = _largura_visivel("walk_up")
	if largura_ref <= 0.0 or largura_cima <= 0.0:
		return
	var escala = ESCALAS["idle"] * largura_ref / largura_cima * AJUSTE_VERTICAL
	escalas_auto["walk_up"] = escala
	escalas_auto["walk_down"] = escala

func _ajustar_escalas_horizontais():
	var altura_ref = _altura_visivel("idle")
	for nome in ["walk", "run"]:
		var altura = _altura_visivel(nome)
		if altura_ref <= 0.0 or altura <= 0.0:
			continue
		escalas_auto[nome] = ESCALAS["idle"] * altura_ref / altura * AJUSTE_HORIZONTAL

func _remover_quadros_repetidos(nome: String):
	if not anim.sprite_frames.has_animation(nome):
		return
	var frames: SpriteFrames = anim.sprite_frames
	var i = frames.get_frame_count(nome) - 1
	while i > 0:
		if _texturas_iguais(frames.get_frame_texture(nome, i), frames.get_frame_texture(nome, i - 1)):
			frames.remove_frame(nome, i)
			if DEBUG_ANIMACAO:
				print("[anim] ", nome, ": quadro ", i, " repetido removido")
		i -= 1

func _texturas_iguais(a: Texture2D, b: Texture2D) -> bool:
	if a == null or b == null:
		return false
	if a == b:
		return true
	var imagem_a = a.get_image()
	var imagem_b = b.get_image()
	if imagem_a == null or imagem_b == null:
		return false
	if imagem_a.get_size() != imagem_b.get_size():
		return false
	return imagem_a.get_data() == imagem_b.get_data()

func _ajustar_velocidade_andar():
	_ajustar_fps_movimento("walk", VELOCIDADE_ANDAR, FATOR_PASSO_WALK, FPS_WALK_MIN, FPS_WALK_MAX)
	_ajustar_fps_movimento("run", VELOCIDADE_CORRER, FATOR_PASSO_RUN, FPS_RUN_MIN, FPS_RUN_MAX)

func _ajustar_fps_movimento(nome: String, velocidade: float, fator_passo: float, fps_min: float, fps_max: float):
	if not anim.sprite_frames.has_animation(nome):
		return
	var quadros = anim.sprite_frames.get_frame_count(nome)
	if quadros <= 0:
		return
	var escala = escalas_auto.get(nome, ESCALAS.get(nome, 0.3)) * FATOR_TAMANHO
	var passo = max(_largura_visivel(nome) * escala * fator_passo, 1.0)
	var ciclos_por_segundo = velocidade / passo
	var fps = clamp(ciclos_por_segundo * quadros, fps_min, fps_max)
	anim.sprite_frames.set_animation_speed(nome, fps)
	if DEBUG_ANIMACAO:
		print("[anim] ", nome, " quadros=", quadros, " passo=", passo, " fps=", fps)

func _estabilizar_quadros():
	for nome in ["walk", "run", "walk_up", "walk_down"]:
		if not anim.sprite_frames.has_animation(nome):
			continue
		var total = anim.sprite_frames.get_frame_count(nome)
		var base_ref = 0.0
		var lista = []
		for i in total:
			var textura = anim.sprite_frames.get_frame_texture(nome, i)
			if textura == null:
				lista.append(0.0)
				continue
			var imagem = textura.get_image()
			if imagem == null:
				lista.append(0.0)
				continue
			var base = float(imagem.get_used_rect().end.y)
			if i == 0:
				base_ref = base
			lista.append(base_ref - base)
		offsets_quadros[nome] = lista

func _ao_mudar_quadro():
	var base = OFFSETS.get(anim.animation, Vector2.ZERO)
	var lista = offsets_quadros.get(anim.animation, null)
	if lista != null and anim.frame < lista.size():
		base += Vector2(0.0, lista[anim.frame])
	anim.offset = base

func _adicionar_animacao_comer():
	if anim.sprite_frames.has_animation("eat"):
		return
	if get_meta("usar_animacao_eating", false) and anim.sprite_frames.has_animation("eating"):
		anim.sprite_frames = anim.sprite_frames.duplicate() as SpriteFrames
		var existentes: SpriteFrames = anim.sprite_frames
		if existentes.get_frame_count("eating") > 0:
			existentes.add_animation("eat")
			existentes.set_animation_speed("eat", existentes.get_animation_speed("eating"))
			existentes.set_animation_loop("eat", false)
			for i in existentes.get_frame_count("eating"):
				existentes.add_frame("eat", existentes.get_frame_texture("eating", i), existentes.get_frame_duration("eating", i))
			return

	var frames: SpriteFrames = anim.sprite_frames
	frames.add_animation("eat")
	frames.set_animation_speed("eat", VELOCIDADE_COMER)
	frames.set_animation_loop("eat", false)
	for i in DURACOES_COMER.size():
		var caminho = PASTA_COMER % i
		if not ResourceLoader.exists(caminho):
			push_warning("Quadro da animação de comer não encontrado: " + caminho)
			continue
		frames.add_frame("eat", load(caminho), DURACOES_COMER[i])
	if frames.get_frame_count("eat") == 0:
		frames.remove_animation("eat")

func _ajustar_escala_comer():
	var largura_ref = _largura_visivel("idale")
	var largura_comer = _largura_visivel("eat")
	if largura_ref <= 0.0 or largura_comer <= 0.0:
		return
	escalas_auto["eat"] = ESCALAS["idle"] * largura_ref / largura_comer * AJUSTE_COMER

func _tocar(nome: String):
	if anim.animation == nome and anim.is_playing():
		return
	anim.speed_scale = 1.0
	anim.offset = OFFSETS.get(nome, Vector2.ZERO)
	var escala = escalas_auto.get(nome, ESCALAS.get(nome, 0.3))
	anim.scale = Vector2.ONE * escala * FATOR_TAMANHO
	anim.play(nome)
	_ao_mudar_quadro()
