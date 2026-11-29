extends Node2D

# Grade local do parque: não inclui a calçada ou a entrada da Amora.
const PASSO = 8.0
const REGIAO = Rect2i(14, -41, 123, 39)
var grade = AStarGrid2D.new()
var pronto = false
var excluir: Array[RID] = []
var forma_deslocamento = CircleShape2D.new()

func _physics_process(_delta: float) -> void:
	if pronto:
		return
	grade.region = REGIAO
	grade.cell_size = Vector2(PASSO, PASSO)
	grade.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	grade.update()

	# Consulta as colisões reais do mapa, ignorando os personagens móveis.
	excluir.clear()
	forma_deslocamento.radius = 5.5
	for no in get_parent().get_children():
		if no is CharacterBody2D:
			excluir.append(no.get_rid())
	var circulo = CircleShape2D.new()
	circulo.radius = 10.0
	var consulta = PhysicsShapeQueryParameters2D.new()
	consulta.shape = circulo
	consulta.collision_mask = 1
	consulta.collide_with_areas = false
	consulta.exclude = excluir
	var espaco = get_world_2d().direct_space_state
	for y in range(REGIAO.position.y, REGIAO.end.y):
		for x in range(REGIAO.position.x, REGIAO.end.x):
			var celula = Vector2i(x, y)
			consulta.transform = Transform2D(0.0, to_global(grade.get_point_position(celula)))
			if not espaco.intersect_shape(consulta, 1).is_empty():
				grade.set_point_solid(celula)
	pronto = true
	set_physics_process(false)

func dentro_do_parque(posicao_global: Vector2) -> bool:
	var p = to_local(posicao_global)
	return p.x >= 108.0 and p.x <= 1092.0 and p.y >= -332.0 and p.y <= -24.0

func _celula_livre(posicao_global: Vector2, validar_acesso: bool = false) -> Vector2i:
	var centro = Vector2i((to_local(posicao_global) / PASSO).round())
	var melhor = Vector2i(-999, -999)
	var menor = INF
	for y in range(centro.y - 5, centro.y + 6):
		for x in range(centro.x - 5, centro.x + 6):
			var candidata = Vector2i(x, y)
			if not grade.is_in_boundsv(candidata) or grade.is_point_solid(candidata):
				continue
			var distancia = grade.get_point_position(candidata).distance_squared_to(to_local(posicao_global))
			if distancia < menor:
				if validar_acesso and not _trecho_livre(posicao_global, to_global(grade.get_point_position(candidata))):
					continue
				menor = distancia
				melhor = candidata
	return melhor

# Verifica a passagem do corpo inteiro, não apenas uma linha entre dois pontos.
func _trecho_livre(origem: Vector2, destino: Vector2) -> bool:
	var consulta = PhysicsShapeQueryParameters2D.new()
	consulta.shape = forma_deslocamento
	consulta.collision_mask = 1
	consulta.collide_with_areas = false
	consulta.exclude = excluir
	consulta.transform = Transform2D(0.0, origem)
	consulta.motion = destino - origem
	var espaco = get_world_2d().direct_space_state
	var fracoes = espaco.cast_motion(consulta)
	if fracoes[0] < 0.999:
		return false
	consulta.transform = Transform2D(0.0, destino)
	consulta.motion = Vector2.ZERO
	return espaco.intersect_shape(consulta, 1).is_empty()

func caminho(origem: Vector2, destino: Vector2) -> PackedVector2Array:
	var resultado = PackedVector2Array()
	if not pronto:
		return resultado
	var inicio = _celula_livre(origem, true)
	var fim = _celula_livre(destino)
	if not grade.is_in_boundsv(inicio) or not grade.is_in_boundsv(fim):
		return resultado
	var caminho_grade = grade.get_point_path(inicio, fim)
	if caminho_grade.is_empty():
		return resultado
	var pontos = PackedVector2Array()
	for ponto in caminho_grade:
		pontos.append(to_global(ponto))
	# Suaviza o caminho, mas só corta curvas quando há espaço para o cachorro.
	var atual = origem
	var i = 0
	while i < pontos.size():
		var escolhido = -1
		for j in range(mini(i + 8, pontos.size() - 1), i - 1, -1):
			if _trecho_livre(atual, pontos[j]):
				escolhido = j
				break
		if escolhido == -1:
			return PackedVector2Array()
		atual = pontos[escolhido]
		resultado.append(atual)
		i = escolhido + 1
	# Alcança a posição exata, caso seja acessível.
	if atual.distance_to(destino) > 1.5 and _trecho_livre(atual, destino):
		resultado.append(destino)
	return resultado
