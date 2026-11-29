extends Control

@export var raio: float = 36.0
@export var margem: float = 12.0
@export var mostrar_agulha_peixe: bool = false

const PIXEL = 3.0
const PIXEL_LETRA = 2.0

const COR_FUNDO = Color(0.15, 0.1, 0.19, 0.92)
const COR_BORDA = Color(0.85, 0.5, 0.55)
const COR_CONTORNO = Color(0.09, 0.05, 0.12)
const COR_NORTE = Color(0.91, 0.31, 0.38)
const COR_PONTAS = Color(0.96, 0.88, 0.8)
const COR_DIAGONAIS = Color(0.6, 0.45, 0.62)
const COR_AGULHA = Color(1.0, 0.78, 0.3)

const GLIFOS = {
	"N": ["X...X", "XX..X", "X.X.X", "X..XX", "X...X"],
	"L": ["X....", "X....", "X....", "X....", "XXXXX"],
	"S": [".XXXX", "X....", ".XXX.", "....X", "XXXX."],
	"O": [".XXX.", "X...X", "X...X", "X...X", ".XXX."],
}

func _ready():
	var lado = (raio + 22.0) * 2.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor_left = 1.0
	anchor_right = 1.0
	anchor_top = 0.0
	anchor_bottom = 0.0
	offset_left = -lado - margem
	offset_right = -margem
	offset_top = margem
	offset_bottom = lado + margem

func _process(_delta):
	if mostrar_agulha_peixe:
		queue_redraw()

func _draw():
	var centro = (size / 2.0).floor()
	var r_celulas = int(round((raio + 8.0) / PIXEL))

	_desenhar_disco(centro, r_celulas)

	var diagonais = [Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(-1, -1)]
	for d in diagonais:
		for k in [3, 4, 5]:
			_celula(centro, d * k, COR_DIAGONAIS)

	var principais = [
		{"dir": Vector2i(0, -1), "nome": "N", "cor": COR_NORTE},
		{"dir": Vector2i(1, 0), "nome": "L", "cor": COR_PONTAS},
		{"dir": Vector2i(0, 1), "nome": "S", "cor": COR_PONTAS},
		{"dir": Vector2i(-1, 0), "nome": "O", "cor": COR_PONTAS},
	]

	var comprimento = int(round(raio * 0.9 / PIXEL))
	for p in principais:
		_desenhar_ponta(centro, p["dir"], comprimento, p["cor"])

	_celula(centro, Vector2i.ZERO, COR_CONTORNO)

	for p in principais:
		var pos = centro + Vector2(p["dir"]) * (raio + 16.0)
		_desenhar_letra(p["nome"], pos, p["cor"])

	if mostrar_agulha_peixe:
		_desenhar_agulha(centro)

func _celula(centro: Vector2, c: Vector2i, cor: Color):
	var origem = (centro - Vector2(PIXEL, PIXEL) * 0.5).floor()
	draw_rect(Rect2(origem + Vector2(c) * PIXEL, Vector2(PIXEL, PIXEL)), cor)

func _desenhar_disco(centro: Vector2, r: int):
	for cy in range(-r, r + 1):
		for cx in range(-r, r + 1):
			var d = sqrt(float(cx * cx + cy * cy))
			if d > r + 0.3:
				continue
			var cor = COR_BORDA if d > r - 1.2 else COR_FUNDO
			_celula(centro, Vector2i(cx, cy), cor)

func _desenhar_ponta(centro: Vector2, dir: Vector2i, comprimento: int, cor: Color):
	var perp = Vector2i(-dir.y, dir.x)
	for d in range(1, comprimento + 1):
		var meia = int(round(2.0 * (1.0 - float(d - 1) / comprimento)))
		for o in range(-meia, meia + 1):
			_celula(centro, dir * d + perp * o, cor)

func _desenhar_letra(nome: String, pos: Vector2, cor: Color):
	var linhas = GLIFOS[nome]
	var topo = (pos - Vector2(5.0, 5.0) * PIXEL_LETRA * 0.5).floor()

	var deslocamentos = [
		Vector2(PIXEL_LETRA, 0.0), Vector2(-PIXEL_LETRA, 0.0),
		Vector2(0.0, PIXEL_LETRA), Vector2(0.0, -PIXEL_LETRA),
	]

	for off in deslocamentos:
		_glifo(linhas, topo + off, COR_CONTORNO)

	_glifo(linhas, topo, cor)

func _glifo(linhas: Array, topo: Vector2, cor: Color):
	for y in linhas.size():
		var linha: String = linhas[y]
		for x in linha.length():
			if linha.substr(x, 1) == "X":
				draw_rect(Rect2(topo + Vector2(x, y) * PIXEL_LETRA, Vector2(PIXEL_LETRA, PIXEL_LETRA)), cor)

func _desenhar_agulha(centro: Vector2):
	var jogador = get_tree().get_first_node_in_group("jogador") as Node2D
	if jogador == null:
		return

	var alvo: Node2D = null
	var menor = INF

	for no in get_tree().get_nodes_in_group("peixe"):
		var peixe = no as Node2D
		if peixe == null or peixe.visible:
			continue

		var distancia = jogador.global_position.distance_to(peixe.global_position)
		if distancia < menor:
			menor = distancia
			alvo = peixe

	if alvo == null:
		return

	var dir = (alvo.global_position - jogador.global_position).normalized()
	var passos = int(round((raio - 4.0) / PIXEL))
	var ultimo := Vector2i.ZERO

	for n in range(1, passos + 1):
		ultimo = Vector2i(int(round(dir.x * n)), int(round(dir.y * n)))
		_celula(centro, ultimo, COR_AGULHA)

	for v in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		_celula(centro, ultimo + v, COR_AGULHA)
