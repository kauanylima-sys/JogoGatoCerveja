extends CharacterBody2D

enum Estado { PATRULHA, ALERTA, PERSEGUICAO, ATAQUE, FAREJAR, RETORNO }

@export var velocidade_patrulha: float = 22.0
@export var velocidade_perseguicao: float = 72.0
# Mantém a leitura de cenas antigas, sem deixar os valores antigos
# sobrescreverem os novos ajustes de dificuldade.
@export_storage var raio_deteccao: float = 30.0
@export_storage var distancia_desistir: float = 60.0
@export var alcance_deteccao: float = 45.0
@export var alcance_perseguicao: float = 140.0
@export var raio_ataque: float = 13.0
@export var tempo_alerta: float = 1.2
@export_storage var tempo_maximo_perseguicao: float = 3.5
@export var duracao_perseguicao: float = 15.0
@export var tolerancia_sem_visao: float = 3.0
@export var tolerancia_sem_rota: float = 2.0
@export var tempo_recuperacao: float = 2.5
@export var pontos_patrulha: PackedVector2Array

@onready var anim: AnimatedSprite2D = $AnimatedSprite2D
@onready var navegacao = get_parent().get_node_or_null("NavegacaoCachorros")
@onready var jogador = get_tree().get_first_node_in_group("jogador")

var estado: Estado = Estado.PATRULHA
var direcao_atual = "frente"
var indice_patrulha = 0
var tempo_estado = 0.0
var tempo_perseguindo = 0.0
var rota = PackedVector2Array()
var indice_rota = 0
var recalcular_em = 0.0
var espera_patrulha = 0.0
var ataque_aplicado = false
var origem_patrulha: Vector2
var destino_rota = Vector2.ZERO
var tempo_travado = 0.0
var tempo_sem_ver = 0.0
var descanso = 0.0
var falha_rota = false
var tempo_sem_rota = 0.0

func _ready() -> void:
	origem_patrulha = position
	_tocar("idle")

func _physics_process(delta: float) -> void:
	if not is_instance_valid(navegacao) or not navegacao.pronto or not is_instance_valid(jogador):
		return
	if jogador.get_meta("em_dialogo", false) or jogador.morto or jogador.venceu or jogador.comendo:
		if estado != Estado.PATRULHA and estado != Estado.RETORNO:
			_mudar_estado(Estado.RETORNO)
		_parar("idle")
		return

	tempo_estado += delta
	recalcular_em -= delta
	descanso = maxf(0.0, descanso - delta)
	var alvo: Vector2 = jogador.get_node("CollisionShape2D").global_position
	var distancia = global_position.distance_to(alvo)
	# A conversa com Amora libera a comida, não a perseguição.
	var pode_perseguir: bool = navegacao.dentro_do_parque(alvo)
	pode_perseguir = pode_perseguir and not jogador.invulneravel_a_cachorros()

	match estado:
		Estado.PATRULHA:
			if descanso <= 0.0 and pode_perseguir and distancia <= alcance_deteccao and _enxerga(alvo):
				_olhar(alvo - global_position)
				_mudar_estado(Estado.ALERTA)
				_parar("latir")
				return
			if espera_patrulha > 0.0:
				espera_patrulha -= delta
				_parar("idle")
				return
			if _seguir(_ponto_patrulha(), velocidade_patrulha, "andar", delta) or falha_rota:
				if not pontos_patrulha.is_empty():
					indice_patrulha = (indice_patrulha + 1) % pontos_patrulha.size()
				espera_patrulha = 0.6
				_limpar_rota()
		Estado.ALERTA:
			_olhar(alvo - global_position)
			_parar("latir")
			if not pode_perseguir or distancia > alcance_perseguicao:
				_mudar_estado(Estado.RETORNO)
			elif tempo_estado >= tempo_alerta:
				tempo_perseguindo = 0.0
				tempo_sem_ver = 0.0
				tempo_sem_rota = 0.0
				_mudar_estado(Estado.PERSEGUICAO)
		Estado.PERSEGUICAO:
			tempo_perseguindo += delta
			if _enxerga(alvo):
				tempo_sem_ver = 0.0
			else:
				tempo_sem_ver += delta
			if not pode_perseguir or distancia > alcance_perseguicao or tempo_perseguindo >= duracao_perseguicao or tempo_sem_ver >= tolerancia_sem_visao:
				_mudar_estado(Estado.FAREJAR)
				_parar("farejar")
			elif distancia <= raio_ataque and _enxerga(alvo):
				_olhar(alvo - global_position)
				_mudar_estado(Estado.ATAQUE)
				ataque_aplicado = false
				_parar("pular")
			else:
				_seguir(alvo, velocidade_perseguicao, "correr", delta, true)
				# Uma falha momentânea de navegação não encerra a perseguição.
				if falha_rota:
					tempo_sem_rota += delta
				else:
					tempo_sem_rota = 0.0
				if tempo_sem_rota >= tolerancia_sem_rota:
					_mudar_estado(Estado.FAREJAR)
					_parar("farejar")
		Estado.ATAQUE:
			_parar("pular")
			if not pode_perseguir:
				_mudar_estado(Estado.RETORNO)
				return
			if tempo_estado >= 0.24 and not ataque_aplicado:
				ataque_aplicado = true
				if distancia <= raio_ataque + 2.0 and _enxerga(alvo):
					jogador.receber_dano_cachorro()
					_mudar_estado(Estado.RETORNO)
					return
			if tempo_estado >= 0.55:
				_mudar_estado(Estado.FAREJAR)
		Estado.FAREJAR:
			_parar("farejar")
			if tempo_estado >= 0.8:
				_mudar_estado(Estado.RETORNO)
		Estado.RETORNO:
			if _seguir(_ponto_patrulha(), velocidade_patrulha, "andar", delta):
				_mudar_estado(Estado.PATRULHA)
				espera_patrulha = 0.6
			elif falha_rota:
				if not pontos_patrulha.is_empty():
					indice_patrulha = (indice_patrulha + 1) % pontos_patrulha.size()
				_mudar_estado(Estado.PATRULHA)
				espera_patrulha = 0.8

func _ponto_patrulha() -> Vector2:
	if pontos_patrulha.is_empty():
		return get_parent().to_global(origem_patrulha)
	return get_parent().to_global(pontos_patrulha[indice_patrulha])

func _mudar_estado(novo: Estado) -> void:
	estado = novo
	if novo == Estado.RETORNO or novo == Estado.FAREJAR:
		descanso = tempo_recuperacao
	velocity = Vector2.ZERO
	tempo_estado = 0.0
	_limpar_rota()

func _limpar_rota() -> void:
	rota = PackedVector2Array()
	indice_rota = 0
	recalcular_em = 0.0
	tempo_travado = 0.0
	falha_rota = false

func _seguir(destino: Vector2, velocidade: float, animacao: String, delta: float, alvo_movel: bool = false) -> bool:
	falha_rota = false
	# Patrulha: mantenha o caminho até chegar ao ponto, sem reiniciar a cada frame.
	# Perseguição: recalcule somente quando o jogador realmente mudar de posição.
	# Após uma falha, aguarde antes de tentar novamente (evita travar em postes).
	if alvo_movel and rota.is_empty() and recalcular_em > 0.0:
		falha_rota = true
		_parar("idle")
		return false
	var precisa_rota = rota.is_empty()
	if alvo_movel and recalcular_em <= 0.0:
		precisa_rota = precisa_rota or destino.distance_to(destino_rota) >= 12.0 or indice_rota >= rota.size()
	if precisa_rota:
		rota = navegacao.caminho(global_position, destino)
		indice_rota = 0
		destino_rota = destino
		recalcular_em = 0.45
	if rota.is_empty():
		_parar("idle")
		falha_rota = true
		return false
	while indice_rota < rota.size() and global_position.distance_to(rota[indice_rota]) <= 1.5:
		indice_rota += 1
	if indice_rota >= rota.size():
		_parar("idle")
		return true
	var deslocamento = rota[indice_rota] - global_position
	var antes = global_position
	var passo = minf(velocidade, deslocamento.length() / maxf(delta, 0.001))
	velocity = deslocamento.normalized() * passo
	move_and_slide()
	var movimento = global_position - antes
	if movimento.dot(deslocamento.normalized()) < passo * delta * 0.25:
		tempo_travado += delta
	else:
		tempo_travado = maxf(0.0, tempo_travado - delta * 2.0)
	if tempo_travado >= 0.35:
		# Não insista contra postes, árvores ou outros corpos.
		_limpar_rota()
		recalcular_em = 0.45
		falha_rota = true
		_parar("idle")
		return false
	if movimento.length_squared() > 0.0001:
		_olhar(movimento)
		_tocar(animacao)
	else:
		_parar("idle")
	return false

# Detecção em 360 graus; paredes e objetos ainda bloqueiam a visão.
func _enxerga(alvo: Vector2) -> bool:
	var consulta = PhysicsRayQueryParameters2D.create(global_position, alvo, 1)
	var excluir: Array[RID] = [get_rid(), jogador.get_rid()]
	consulta.exclude = excluir
	return get_world_2d().direct_space_state.intersect_ray(consulta).is_empty()

func _olhar(direcao: Vector2) -> void:
	if direcao.length_squared() < 0.01:
		return
	if absf(direcao.x) > absf(direcao.y):
		direcao_atual = "direita" if direcao.x > 0.0 else "esquerda"
	else:
		direcao_atual = "frente" if direcao.y > 0.0 else "costas"

func _parar(animacao: String) -> void:
	velocity = Vector2.ZERO
	_tocar(animacao)

func _tocar(animacao: String) -> void:
	var nome = animacao + "_" + direcao_atual
	if anim.animation != nome or not anim.is_playing():
		anim.play(nome)
	# A velocidade visual acompanha a velocidade de deslocamento.
	anim.speed_scale = 0.8 if animacao == "andar" else (0.6 if animacao == "correr" else 1.0)
