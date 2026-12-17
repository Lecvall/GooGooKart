extends Node3D
## Une zone d'impact annoncée sur la chaussée. Le même repère sert au dessin
## et à la détection. Aucun corps solide ne peut retenir le kart sur la piste.
enum Type { ROCHER, GRENADE, OBUS }
const AVIS := 2.15
const IMPACT := 0.46
const VOL := 0.93
const RAYON := 3.25

var type: Type
var cibles: Array[Transform3D] = []
var periode: float
var decalage: float
var lanceur: Node3D
var projectile := Node3D.new()
var mire := Node3D.new()
var onde := Node3D.new()
var viseur: MeshInstance3D
var actif := false
var numero := -1
var cible := Transform3D.IDENTITY
var cap_initial := 0.0
var depart := Vector3.ZERO

func configurer(piste: Node, nature: Type, sites: Array, retard: float, origine: Node3D = null) -> void:
	type = nature
	lanceur = origine
	decalage = retard
	periode = 3.25 if lanceur else 4.65
	for i in range(3 * sites.size()):
		var repere: Transform3D = piste.repere(sites[i % sites.size()])
		var voie: float = [-5.0, 0.0, 5.0][(i+int(retard*2))%3]
		cibles.append(repere.translated_local(Vector3(voie,0.12,0)))
	add_child(mire)
	add_child(onde)
	add_child(projectile)
	_anneau(mire, RAYON-0.37, RAYON, "ff3437")
	viseur = _anneau(mire, 2.4, 2.59, "ffdf6e")
	for i in 4:
		var marque := BoxMesh.new()
		marque.size = Vector3(.35,.07,1.42)
		var orientation := Basis(Vector3.UP, i*PI/2)
		var repere_mire := _piece(mire,marque,orientation*Vector3(0,.05,2.77),"fff1ba",true)
		repere_mire.basis = orientation
	_anneau(onde, 2.8, RAYON, "ffbf41")
	for i in 7:
		var angle := TAU*i/7
		var rayon := 1.86 if i%2 else 1.47
		_boule(onde,Vector3(cos(angle)*rayon,1.4 if i%2 else .75,sin(angle)*rayon),1.42 if i%2 else 1.14,"ff6a29" if i%2 else "ffd751",true)
	if type == Type.ROCHER:
		_boule(projectile,Vector3.ZERO,2.18,"48576c")
		_boule(projectile,Vector3(.58,.8,.29),1.63,"8490a2")
		_boule(projectile,Vector3(-1,-.38,.54),1.37,"354251")
	else:
		var r := .87 if type == Type.GRENADE else 1.26
		_boule(projectile,Vector3.ZERO,r,"214b39" if type == Type.GRENADE else "212739")
		_anneau(projectile, r*.82, r*1.1, "ff552a")
		_boule(projectile,Vector3.UP*r,.29,"ffd469",true)

func _piece(parent: Node3D, forme: Mesh, p: Vector3, couleur: String, lumineux: bool) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(couleur)
	if lumineux:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	piece.material_override = mat
	piece.mesh = forme
	piece.position = p
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(piece)
	return piece

func _anneau(parent: Node3D, r: float, rayon: float, couleur: String) -> MeshInstance3D:
	var anneau := TorusMesh.new()
	anneau.inner_radius = r
	anneau.outer_radius = rayon
	anneau.rings = 32
	anneau.ring_segments = 5
	return _piece(parent,anneau,Vector3.ZERO,couleur,true)

func _boule(parent: Node3D, p: Vector3, rayon: float, couleur: String, lumineux := false) -> void:
	var volume := SphereMesh.new()
	volume.radial_segments = 7
	volume.rings = 3
	volume.radius = rayon
	volume.height = rayon*1.9
	_piece(parent,volume,p,couleur,lumineux)

func animer(temps: float) -> void:
	var t := temps+decalage
	var cycle := floori(t/periode)
	var age := fmod(t,periode)
	if cycle != numero:
		numero = cycle
		cible = cibles[cycle%cibles.size()]
		mire.transform = cible
		onde.transform = cible
		if lanceur:
			var avant := cibles[posmod(cycle-1,cibles.size())].origin - lanceur.position
			cap_initial = atan2(avant.x,avant.z)
		else:
			depart = cible * Vector3(-16,20,0)
	if lanceur:
		var direction := (cible.origin-lanceur.position).slide(Vector3.UP).normalized()
		var angle := atan2(direction.x,direction.z)
		lanceur.rotation.y = lerp_angle(cap_initial,angle,smoothstep(0,.72,age))
		if type == Type.OBUS:
			depart = lanceur.position + direction*24.5 + Vector3.UP*15
		else:
			var bras: Node3D = lanceur.get_node("BrasGarde")
			var geste := smoothstep(.83, AVIS-VOL, age) - smoothstep(AVIS-VOL,1.78,age)
			bras.rotation.x = geste*1.1
			# À la libération, figer le point de départ même si le bras redescend.
			var bras_depart := Transform3D(Basis(Vector3.RIGHT,bras.rotation.x if age < AVIS-VOL else 1.1),bras.position)
			depart = lanceur.transform * (bras_depart * Vector3(2.22,5.29,.22))
	mire.visible = age < AVIS
	projectile.visible = (type == Type.GRENADE or age >= AVIS-VOL) and age < AVIS
	actif = age >= AVIS and age < AVIS+IMPACT
	onde.visible = actif
	if mire.visible:
		viseur.scale = Vector3.ONE * (1.0-.82*age/AVIS)
	if projectile.visible:
		var u := clampf((age-AVIS+VOL)/VOL,0,1)
		var arche := 3.2 if type == Type.ROCHER else 10.0
		projectile.position = depart.lerp(cible.origin,u)+Vector3.UP*(4.0*arche*u*(1-u)+.6*u)
		projectile.rotation = Vector3(u*TAU,u*PI,u*TAU)
	if actif:
		var u := (age-AVIS)/IMPACT
		onde.scale = Vector3(1,.24+sin(u*PI)*1.48,1)

func touche(p: Vector3) -> bool:
	if not actif:
		return false
	var local := cible.affine_inverse() * p
	return absf(local.y) < 2.9 and Vector2(local.x,local.z).length_squared() <= RAYON*RAYON

func perte() -> int:
	return [14,16,19][type]
