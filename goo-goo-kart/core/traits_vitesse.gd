## Traits effilés dessinés entre le monde 3D et le filtre d’écran (calque 1).
extends CanvasLayer

const NOMBRES := [11, 8, 11, 8]

var _dessin := MeshInstance2D.new()
var _matiere := ShaderMaterial.new()
var _phase := 0.0


func _ready() -> void:
	layer = 0
	_matiere.shader = preload("res://core/traits_vitesse.gdshader")
	_dessin.material = _matiere
	_dessin.mesh = _creer_couronne()
	add_child(_dessin)
	get_viewport().size_changed.connect(_redimensionner)
	_redimensionner()
	hide()


func actualiser(intensite: float, delta: float, qualite_basse: bool) -> void:
	visible = intensite > 0.005
	if not visible:
		return
	_phase = fposmod(_phase + delta * lerpf(0.85, 2.3, intensite), 1.0)
	_matiere.set_shader_parameter("phase", _phase)
	_matiere.set_shader_parameter("intensite", intensite)
	_matiere.set_shader_parameter("qualite_basse", qualite_basse)


func _redimensionner() -> void:
	var taille := get_viewport().get_visible_rect().size
	_matiere.set_shader_parameter("taille", taille)
	RenderingServer.canvas_item_set_custom_rect(_dessin.get_canvas_item(), true, Rect2(Vector2.ZERO, taille))


func _creer_couronne() -> ArrayMesh:
	# Un seul maillage pour le pourtour. Chaque rectangle porte son point
	# d’arrivée sur le bord, une graine de variation et sa disponibilité en basse qualité.
	var maillage := SurfaceTool.new()
	maillage.begin(Mesh.PRIMITIVE_TRIANGLES)
	var coins := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	for cote in NOMBRES.size():
		var nombre: int = NOMBRES[cote]
		for i in nombre:
			var graine := fposmod((i + cote * 13) * 0.618034, 1.0)
			var position_bord := (i + lerpf(0.2, 0.8, graine)) / nombre
			var bord: Vector2 = [
				Vector2(position_bord, 0), Vector2(1, position_bord),
				Vector2(position_bord, 1), Vector2(0, position_bord)
			][cote]
			var basse := 0.0 if i % 3 == 1 else 1.0
			for indice in [0, 1, 2, 0, 2, 3]:
				var coin: Vector2 = coins[indice]
				maillage.set_uv(coin)
				maillage.set_color(Color(bord.x, bord.y, graine, basse))
				maillage.add_vertex(Vector3(coin.x, coin.y, 0))
	return maillage.commit()
