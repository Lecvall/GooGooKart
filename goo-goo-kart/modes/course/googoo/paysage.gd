extends RefCounted
## Décors sans collision. Un lot par couple forme / matériau, même pour les
## petites pièces des toitures, les branches et les lampions du festival.

var jardin: Node
var hasard := RandomNumberGenerator.new()
var lots := {}
var formes := {}


func construire(parent: Node, trace: Curve3D, pont: Curve3D) -> void:
	jardin = parent
	hasard.seed = 60409
	var boule := SphereMesh.new()
	boule.radial_segments = 8
	boule.rings = 4
	var fut := CylinderMesh.new()
	fut.radial_segments = 7
	fut.bottom_radius = 0.53
	fut.top_radius = 0.33
	fut.height = 1
	formes = {"boule": boule, "bloc": BoxMesh.new(), "fut": fut}
	horizon()
	rives(trace, pont)
	for d in [16, 51, 65, 79, 91]:
		guirlande(jardin.repere(trace, d))
	for d in [239, 265, 290]:
		var pose: Transform3D = jardin.repere(trace, d)
		var l: Vector2 = jardin.largeurs(trace, d)
		carpes(pose.translated_local(Vector3(-l.x - 1.3, 0, 0)), -1)
		carpes(pose.translated_local(Vector3(l.y + 1.3, 0, 0)), 1)
	pagode(Vector3(-48, -0.5, -46), 3, 0.88)
	pagode(Vector3(29, -0.5, -56), 5, 1.15)
	pagode(Vector3(91, -0.5, 53), 2, 1.1)
	pagode(Vector3(-51, -0.5, 12), 2, 0.76)
	for i in 12:
		var a := i * TAU / 12
		var p := jardin.STATUE as Vector3
		var bord := p + Vector3(cos(a) * 9.5, 0, sin(a) * 9.5)
		lanterne(bord, 1.5)
	for cle: String in lots:
		var poses: Array[Transform3D] = []
		poses.assign(lots[cle])
		var lot: MultiMeshInstance3D = jardin.lot(formes[cle.get_slice("/", 0)], cle.get_slice("/", 1), poses, jardin)
		lot.name = cle.replace("/", "_")
		if cle.ends_with("or") or cle.ends_with("ambre"):
			lot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func ajouter(forme: String, ton: String, pos: Vector3, taille: Vector3, base := Basis.IDENTITY) -> void:
	var cle := forme + "/" + ton
	if not lots.has(cle):
		lots[cle] = []
	lots[cle].append(Transform3D(base.scaled_local(taille), pos))


func tige(a: Vector3, b: Vector3, diametre: float, ton: String, forme := "fut") -> void:
	var axe := b - a
	ajouter(forme, ton, (a + b) / 2, Vector3(diametre, axe.length(), diametre),
		Basis(Quaternion(Vector3.UP, axe.normalized())))


func horizon() -> void:
	var eau := PlaneMesh.new()
	eau.size = Vector2(700, 700)
	jardin.instance(eau, "lac", jardin, Transform3D(Basis.IDENTITY, Vector3.DOWN * 2.45))
	# Deux crêtes continues avec des vallées brumeuses entre les sommets.
	for couche in 2:
		var outil := SurfaceTool.new()
		outil.begin(Mesh.PRIMITIVE_TRIANGLES)
		var precedent: Array[Vector3] = []
		for i in 161:
			var a := TAU * (i % 160) / 160
			var flanc := Vector3(cos(a), 0, sin(a))
			var r := 150 + couche * 83 + sin(9*a)*10
			var h := (23 + 9*sin(7*a + couche) + 6*cos(15*a) + 3*cos(32*a)) * (1 + couche)
			var points: Array[Vector3] = [flanc * (r-40) + Vector3.DOWN*4,
				flanc * (r-19) + Vector3.UP*h*0.49, flanc*r + Vector3.UP*h]
			for k in 2:
				if i == 0:
					break
				var normale := (points[k+1]-points[k]).cross(precedent[k]-points[k]).normalized()
				jardin.quad(outil, precedent[k], points[k], points[k+1], precedent[k+1], normale)
			precedent = points
		var relief: MeshInstance3D = jardin.instance(outil.commit(), "montagne" if couche else "colline", jardin)
		relief.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for ilot in [Vector3(-42, -4, -38), Vector3(21, -4, -43), Vector3(88, -4, 56),
			Vector3(-48, -4, 9), Vector3(0, -4, 36), Vector3(12, -4, 7)]:
		ajouter("boule", "herbe", ilot, Vector3(48, 9, 44))
		for i in 11:
			var a := i * 2.4
			var p: Vector3 = ilot + Vector3(cos(a) * 14, 3.2, sin(a) * 15)
			if p.distance_to(jardin.STATUE) > 15 and (p.x > -33 or p.z < -10):
				arbre(p, hasard.randf_range(0.9, 1.5), i % 3 == 0)


func rives(trace: Curve3D, pont: Curve3D) -> void:
	# La chaussée surplombe un talus, puis une promenade dallée et la berge.
	var n := ceili(trace.get_baked_length() / 0.85)
	var tons := ["pierre", "herbe", "promenade", "herbe", "roche"]
	var outils: Array[SurfaceTool] = []
	for ton in tons:
		var outil := SurfaceTool.new()
		outil.begin(Mesh.PRIMITIVE_TRIANGLES)
		outils.append(outil)
	for cote: float in [-1.0, 1.0]:
		var avant: Array[Vector3] = []
		for i in range(n + 1):
			var d := trace.get_baked_length() * i / n
			var pose: Transform3D = jardin.repere(trace, d)
			var l: Vector2 = jardin.largeurs(trace, d)
			var x := -l.x if cote < 0 else l.y
			var p := pose * Vector3(x, 0, 0)
			var ext := pose.basis.x * cote
			var a := TAU * i / n
			var onde := 1.1 * sin(13*a) + 0.54 * cos(29*a)
			var largeur := 8.5 + onde * 1.6
			var profil: Array[Vector3] = [p, p + ext*0.4 - Vector3.UP*0.16,
				p + ext*(3.4+onde) - Vector3.UP*0.3, p + ext*(5.2+onde) - Vector3.UP*0.3,
				p + ext*largeur - Vector3.UP*0.65, p + ext*(largeur+1.6) - Vector3.UP*3.1]
			if i:
				for k in outils.size():
					var normale: Vector3 = (Vector3.UP + ext * [0.5, 0.1, 0.0, 0.15, 1.6][k]).normalized()
					jardin.quad(outils[k], avant[k], avant[k+1], profil[k+1], profil[k], normale)
			avant = profil
			# Dégager à la fois les deux raccords et le champ sur la statue.
			if pont.get_closest_point(p).distance_to(p) < 14:
				continue
			if i % 3 == 0:
				var pos := profil[4]
				var taille := hasard.randf_range(1.6, 3.5)
				ajouter("boule", "roche", pos - Vector3.UP*0.5, Vector3(taille, 2.5, taille*1.3), pose.basis)
			if i % 14 == 3:
				lanterne(p + ext*1.25 - Vector3.UP*0.25, 1)
			if i % 4 == 2:
				var racine := p + ext * hasard.randf_range(1.3, 2.0) - Vector3.UP*0.25
				for k in 3:
					var centre := racine + pose.basis.z * (k - 1) * 0.76
					ajouter("boule", "pin" if k != 1 else "feuille", centre, Vector3(1.6, hasard.randf_range(0.8, 1.8), 1.6))
					if i % 12 == 2:
						ajouter("boule", "rose_clair", centre + Vector3.UP*0.5, Vector3(0.65, 0.4, 0.7))
			var vue := cote > 0 and d > 292 and d < 467
			if not vue and i % 8 == (0 if cote < 0 else 4):
				var pied := profil[4].lerp(profil[3], 0.5)
				if pont.get_closest_point(pied).distance_to(pied) > 10:
					arbre(pied, hasard.randf_range(0.72, 1.48), hasard.randf() < 0.32)
			if (d < 26 or d > 479 or (d > 240 and d < 301)) and i % 9 == 0:
				banniere(p + ext * 0.95, pose.basis, d > 200 and d < 301)
	for k in outils.size():
		jardin.instance(outils[k].commit(), tons[k], jardin)


func arbre(p: Vector3, taille: float, pin: bool) -> void:
	var angle := hasard.randf() * TAU
	var haut := p + Vector3(cos(angle)*0.7, 3.1, sin(angle)*0.7)*taille
	tige(p - Vector3.UP*0.6, haut, 0.94*taille, "tronc")
	for i in 5:
		var a := angle + i * 2.4
		var r := (1.0 - i * 0.18) * hasard.randf_range(2.0, 3.0)
		var bout := haut + Vector3(cos(a)*r, (0.8 + i*(1.1 if pin else 0.58)), sin(a)*r)*taille
		tige(haut.lerp(p, 0.32), bout, 0.41*taille, "tronc")
		var base := Basis(Vector3.UP, a)
		var diametre := (3.2 + r*0.87) * taille
		var epaisseur := (1.55 if pin else 3.25)*taille
		ajouter("boule", "pin" if pin else "rose_fonce", bout, Vector3(diametre, epaisseur, diametre*0.86), base)
		var couleur := "feuille" if pin else ("rose_clair" if i > 2 else "rose")
		ajouter("boule", couleur, bout + Vector3.UP*epaisseur*0.24, Vector3(diametre*0.94, epaisseur*0.8, diametre), base)


func lanterne(p: Vector3, taille: float) -> void:
	tige(p, p + Vector3.UP*taille*1.23, 0.44*taille, "pierre")
	for etage in [[0.27, 0.76, 0.27, "roche"], [1.12, 0.74, 0.17, "encre"],
			[1.46, 0.56, 0.58, "ambre"], [1.78, 0.93, 0.21, "encre"], [1.99, 0.43, 0.25, "or"]]:
		ajouter("bloc", etage[3], p + Vector3.UP * taille * etage[0], Vector3(etage[1], etage[2], etage[1])*taille)


func banniere(p: Vector3, base: Basis, plaine: bool) -> void:
	tige(p-Vector3.UP, p+Vector3.UP*5.2, 0.14, "joint")
	var centre := p + Vector3.UP*3.53 + base.x*0.62
	ajouter("bloc", "turbo" if plaine else "rouge", centre, Vector3(1.09, 2.84, 0.08), base)
	ajouter("boule", "ivoire", centre, Vector3(0.76, 0.76, 0.14), base)
	for h in [-1.17, 1.17]:
		ajouter("bloc", "or", centre + Vector3.UP*h, Vector3(1.11, 0.12, 0.12), base)


func pagode(p: Vector3, etages: int, taille: float) -> void:
	ajouter("bloc", "roche", p - Vector3.UP*1.4, Vector3(13*taille, 4.5, 13*taille))
	for i in etages:
		var base := p + Vector3.UP * (0.78 + i*4.25) * taille
		var r := (4.8 - i*0.54)*taille
		ajouter("bloc", "ivoire", base + Vector3.UP*1.48*taille, Vector3(1.8*r, 3*taille, 1.8*r))
		for cote in 4:
			var axe := Basis(Vector3.UP, cote*PI/2)
			for k in range(-2, 3):
				var pied := base + axe * Vector3(k*r*0.47, 0, r*0.95)
				tige(pied, pied + Vector3.UP*3.1*taille, 0.44*taille, "rouge", "bloc")
			for h in [0.35, 2.65]:
				ajouter("bloc", "joint", base + axe * Vector3(0, h*taille, r*0.94), Vector3(2*r, 0.27*taille, 0.3*taille), axe)
			# Les extrémités des avant-toits se relèvent vers les angles.
			for k in range(-3, 4):
				var bord := base + axe * Vector3(k*(r+2*taille)/3.45, (3.12+0.07*k*k)*taille, r+taille)
				ajouter("bloc", "encre", bord, Vector3((r+2*taille)*0.32, 0.36*taille, 2.7*taille), axe * Basis(Vector3.RIGHT, 0.19))
				ajouter("bloc", "or", bord + axe * Vector3(0, -0.23, 1.29)*taille, Vector3((r+2*taille)*0.32, 0.13*taille, 0.16*taille), axe)
		for j in 4:
			var largeur := 2*r + (1.2 - j*0.61)*taille
			ajouter("bloc", "toit", base + Vector3.UP*(3.4+j*0.32)*taille, Vector3(largeur, 0.41*taille, largeur))
	var toit := p + Vector3.UP*(etages*4.25+1.1)*taille
	tige(toit, toit + Vector3.UP*4*taille, 0.42*taille, "or")
	for i in 4:
		ajouter("boule", "or", toit + Vector3.UP*i*0.82*taille, Vector3(1.75-i*0.29, 0.58, 1.75-i*0.29)*taille)


func guirlande(pose: Transform3D) -> void:
	var precedent := Vector3.ZERO
	for i in range(-6, 7):
		var noeud := pose * Vector3(i*1.35, 6.3 + i*i*0.058, 0)
		if i != -6:
			tige(precedent, noeud, 0.065, "joint")
		precedent = noeud
		if absi(i) == 6:
			tige(noeud-Vector3.UP*9, noeud, 0.25, "joint")
			continue
		var lampe := noeud-Vector3.UP*0.6
		ajouter("boule", "ambre" if i % 2 == 0 else "rouge", lampe, Vector3(0.82, 1.1, 0.82))
		for y in [-0.48, 0.48]:
			ajouter("fut", "encre", lampe + Vector3.UP*y, Vector3(0.51, 0.2, 0.51))
		tige(lampe-Vector3.UP*0.57, lampe-Vector3.UP*0.91, 0.12, "or")


func carpes(pose: Transform3D, cote: float) -> void:
	var mat := pose.origin
	tige(mat - Vector3.UP, mat + Vector3.UP*10, 0.23, "joint")
	ajouter("boule", "or", mat + Vector3.UP*10, Vector3.ONE*0.58)
	for i in 3:
		var facteur := 1.0 - i*0.15
		var base := pose.basis * Basis(Vector3.BACK, cote*0.18)
		var tete := mat + Vector3.UP*(9-i*2.15) - base.x*cote
		var queue := tete - base.x*cote*4.5*facteur
		var teinte: String = ["turbo", "rouge", "or"][i]
		tige(mat + Vector3.UP*(9.3-i*2.15), tete, 0.07, "encre")
		tige(tete, queue, 1.5*facteur, teinte)
		for j in 3:
			var centre := tete.lerp(queue, j*0.21)
			tige(centre, centre - base.x*cote*0.17, (1.91-j*0.14)*facteur, "ivoire")
		var oeil := tete.lerp(queue, 0.15) + base.z*0.65*facteur
		ajouter("boule", "ivoire", oeil, Vector3.ONE*0.56*facteur)
		ajouter("boule", "encre", oeil + base.z*0.15*facteur, Vector3.ONE*0.35*facteur)
		for sens in [-1, 1]:
			tige(queue, queue + (base.y*sens*0.63 - base.x*cote*0.97)*facteur, 0.59*facteur, teinte)
