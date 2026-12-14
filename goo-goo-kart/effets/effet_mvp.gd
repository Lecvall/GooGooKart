extends Node3D
## Animation des modèles et assemblage des particules. Chaque scène peut remplacer cet assemblage.

@export var type: String
@export var couleur := Color.WHITE
@export var rayon := 1.0
@export var duree := 0.6

const POLICE := preload("res://ui/polices/texte.tres")

const BLEU := Color("#63cafc")
const ROSE := Color("#ff7799")
const VERT := Color("#a5ec46")
const SAUCE := Color("#e66c23")
const SOMBRE := Color("#28223d")
const OR := Color("#ffd451")
const LAIT := Color("#fff4d3")
const PEINTURE := preload("res://effets/peinture.tres")
const BOUCLIER := preload("res://effets/bouclier.gdshader")
const ONDE := preload("res://effets/onde.gdshader")
const GLITCH := preload("res://effets/mine.gdshader")
const ICONES := {"googoo":"◉", "hmigo":"✦", "remy":"♨", "margeniol":"⌖", "carbo":"➤",
	"vinaigre":"◆", "dj_alpinus":"♫"}
const MENTHE := Color("#6effdd")
const VIOLET := Color("#c486ff")
const FRAISE := Color("#c4122f")
const POMME := Color("#b9d63c")
const FEUILLE := Color("#3f9b3a")
const TIGE := Color("#6b4423")
const CRANE := Color("#8a3cf0")
const CRANE_OMBRE := Color("#3a1066")
const FEU := Color("#ff7a1a")
const FEU_COEUR := Color("#ffd23f")
## Jet de la Sauce Lawin : blanc chaud à la bouche, rouge puis fumée au bout.
const FEU_DEGRADE := [[0.0, Color("#fff6c8")], [.15, Color("#ffd23f")], [.45, Color("#ff7a1a")],
	[.75, Color("#d22a16", .85)], [1.0, Color("#3a1a1a", 0)]]
const ROUGE := Color("#ff2d2d")
const CACA := Color("#7a4a1e")
const CACA_CLAIR := Color("#a8682c")
const OLIVE := Color("#55612a")
const DUREE_LASER := .4
const BOUCHE_LASER := Vector3(0,-.42,-.3) # Entre les deux canons du drone.
const IMPACT_LASER := Vector3(0,-2.1,-.45)
static var maillages := {}

var age := 0.0
var pieces: Array[Node3D] = []
var texte: Label3D
var resultat := ""
var traines: MultiMeshInstance3D
var gouttes: MultiMeshInstance3D
var points := PackedVector3Array()
var orientations: Array[Basis] = []
var prochain_point := 0.0
var age_visible := 0.0
var cible_transfert := Vector3.ZERO
var origine_transfert := Vector3.ZERO
var hauteur_onde := 0.0
var fondu := -1.0
var laser: Node3D
var laser_restant := 0.0
var porteur: Node3D
var cible_visible := false
var marqueur_caca: Node3D

func _ready() -> void:
	for objet: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		if objet.mesh and objet.mesh.get_surface_count() == 1:
			var materiau := objet.get_active_material(0)
			if materiau and materiau.resource_name == "Émail peint":
				objet.material_override = PEINTURE
		if type != "carbo":
			objet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	match type:
		"knacki":
			fumee(Vector3(0,-1.05,0), Vector3.DOWN, Color("#dad1e9"), 13)
		"boost":
			fumee(Vector3(.66,1.38,1.1), Vector3(.14,.28,1), Color("#94c532"), 22)
			gouttes = nuage("bague", VERT, 9)
			traines = nuage("boite", Color("#e2ff94"), 6)
		"bouclier":
			forme("bouclier", VERT, Vector3(0,.82,0), Vector3(2.85, 2.45, 3.45))
		"frappe":
			forme("bouclier", Color("#69d8ff80"), Vector3(0,.92,0), Vector3(3.35, 2.75, 4.0))
			forme("bague", Color("#7eeaffb0"), Vector3(0,.16,0), Vector3(3.35,.07,4.0))
		"mine":
			pieces.append($Modele)
			var panneau := forme("glitch", ROSE, Vector3(0,.32,0), Vector3(.49,.23,.49), $Modele)
			panneau.rotation.y = PI / 4
		"flaque":
			pieces.append($Modele)
			gouttes = nuage("bulle", VERT, 10)
		"commandes_folles":
			gouttes = nuage("bulle", VERT, 13)
			traines = nuage("bulle", Color("#e3ef43"), 10)
		"bras":
			etiquette("HMIGOOOO", BLEU, 2.4)
		"paralyse":
			forme("bague", OR, Vector3(0,.14,0), Vector3(2.25,.08,2.55))
			for i in 3:
				var etoile := Label3D.new()
				etoile.font = POLICE
				etoile.text = "★"
				etoile.modulate = OR
				etoile.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				etoile.font_size = 56
				etoile.pixel_size = .012
				add_child(etoile)
				pieces.append(etoile)
		"missile", "ordres_remy":
			var remy := Node3D.new()
			add_child(remy)
			pieces.append(remy)
			rongeur(remy)
			if type == "missile":
				fumee(Vector3(0,.55,.55), Vector3.BACK, Color("#f6c093"), 12)
		"drone":
			for i in 4:
				pieces.append(get_node("Rotor%d" % i))
			laser = Node3D.new()
			add_child(laser)
			laser.hide()
			var rayon_laser := Node3D.new()
			laser.add_child(rayon_laser)
			rayon_laser.position = (BOUCHE_LASER + IMPACT_LASER) / 2
			rayon_laser.quaternion = Quaternion(Vector3.UP, (BOUCHE_LASER - IMPACT_LASER).normalized())
			rayon_laser.scale.y = BOUCHE_LASER.distance_to(IMPACT_LASER)
			pieces.append(forme("disque", ROUGE, Vector3.ZERO, Vector3.ONE, rayon_laser))
			pieces.append(forme("disque", Color(ROUGE, .4), Vector3.ZERO, Vector3.ONE, rayon_laser))
			pieces.append(forme("bulle", LAIT, IMPACT_LASER, Vector3.ONE, laser))
			pieces.append(forme("bague", ROUGE, IMPACT_LASER, Vector3.ONE, laser))
			gouttes = nuage("boite", OR, 10)
			gouttes.reparent(laser)
		"carbo":
			traines = nuage("disque", Color("#f4e3b5"), 20)
			traines.material_override = preload("res://assets/pilotes/carbo/trainee.tres")
			traines.top_level = true
			traines.global_transform = Transform3D.IDENTITY
			traines.multimesh.visible_instance_count = 0
			gouttes = $Lardons
			# Allouer à l'exécution : l'export headless ne sérialise pas de tampon GPU vide.
			gouttes.multimesh.instance_count = 40
			gouttes.reparent(traines, false)
		"explosion", "elimination", "eclatement", "transfert", "reapparition":
			var teinte: Color = {"explosion":SAUCE, "elimination":ROSE, "eclatement":BLEU,
				"transfert":Color("#ff6456"), "reapparition":BLEU}[type]
			var cercle := preload("res://effets/zone_sol.gd").new(teinte if couleur == Color.WHITE else couleur)
			add_child(cercle)
			pieces.append(cercle)
			pieces.append(forme("bulle", teinte, Vector3.ZERO, Vector3.ONE))
			if type == "explosion":
				pieces.append(forme("bulle", LAIT, Vector3.ZERO, Vector3.ONE))
			var fragment := "eclat" if type == "eclatement" else "boite"
			gouttes = nuage("bulle" if type == "explosion" else fragment, teinte, 14)
		"degats": etiquette("−100", Color("#ff5f64"), 1.45)
		"aleatoire": etiquette("◉", Color("#dcb8ff"), 2.12)
		"sbire":
			pieces.append($Modele)
		"pot_fraises", "pot_pommes":
			var pot := Node3D.new()
			add_child(pot)
			pieces.append(pot)
			var confiture := FRAISE if type == "pot_fraises" else POMME
			forme("cylindre", confiture, Vector3.ZERO, Vector3(.80,.86,.80), pot)
			forme("cylindre", LAIT, Vector3(0,-.03,0), Vector3(.82,.38,.82), pot)
			forme("cylindre", confiture.darkened(.35), Vector3(0,.50,0), Vector3(.74,.20,.74), pot)
			forme("cylindre", LAIT, Vector3(0,.43,0), Vector3(.98,.05,.98), pot)
			fruit(pot, Vector3(0,.80,0), 1.0)
			fumee(Vector3.ZERO, Vector3.DOWN, confiture, 14)
		"elastique":
			pieces.append(forme("cylindre", FRAISE, Vector3.ZERO, Vector3.ONE))
			traines = nuage("bulle", FRAISE, 16)
			for morceau: Node3D in [pieces[0], traines]:
				morceau.top_level = true
				morceau.global_transform = Transform3D.IDENTITY
			# Le kart ramené est couvert de confiture.
			for i in 5:
				var angle := i * TAU / 5
				forme("bulle", FRAISE, Vector3(sin(angle) * .62, .82 + (i % 2) * .2, cos(angle) * .75), Vector3(.8,.45,.8))
		"evanoui":
			etiquette("Zzz", LAIT, 2.3)
			for i in 3:
				var pomme := Node3D.new()
				add_child(pomme)
				fruit(pomme, Vector3.ZERO, 1.0)
				pieces.append(pomme)
		"faaah":
			# Crâne violet qui hurle au-dessus du kart. Origine au niveau des yeux.
			var crane := Node3D.new()
			add_child(crane)
			pieces.append(crane)
			forme("bulle", CRANE, Vector3(0,.18,0), Vector3(1.0,.92,.95), crane)
			forme("bulle", CRANE, Vector3(0,-.2,-.06), Vector3(.72,.5,.7), crane)
			for signe in [-1, 1]:
				forme("bulle", CRANE_OMBRE, Vector3(signe * .2,.02,-.4), Vector3(.27,.3,.12), crane)
				forme("bulle", Color("#e9d4ff"), Vector3(signe * .2,.04,-.45), Vector3.ONE * .07, crane)
			forme("eclat", CRANE_OMBRE, Vector3(0,-.18,-.42), Vector3(.09,.07,.1), crane).rotation.x = PI
			for i in 4:
				forme("boite", LAIT, Vector3((i - 1.5) * .1,-.36,-.35), Vector3(.075,.09,.05), crane)
			# La mâchoire pivote sous les dents pour crier.
			var machoire := Node3D.new()
			crane.add_child(machoire)
			machoire.position = Vector3(0,-.38,-.05)
			pieces.append(machoire)
			forme("bulle", CRANE, Vector3(0,-.1,-.12), Vector3(.62,.22,.5), machoire)
			for i in 4:
				forme("boite", LAIT, Vector3((i - 1.5) * .1,.0,-.33), Vector3(.075,.08,.05), machoire)
			etiquette("FAAAAH", CRANE.lightened(.35), .95)
			texte.font_size = 64
			fumee(Vector3(0,-.5,0), Vector3.DOWN, CRANE, 12)
		"lawin":
			# Petit feu grognon au-dessus du kart, comme sur l'icône : il lance un regard noir.
			var feu := Node3D.new()
			add_child(feu)
			pieces.append(feu)
			forme("bulle", FEU, Vector3.ZERO, Vector3(.66,.62,.55), feu)
			forme("cone", FEU, Vector3(-.02,.5,0), Vector3(.48,.75,.42), feu).rotation.z = .12
			for signe in [-1, 1]:
				forme("cone", FEU, Vector3(signe * .25,.32,0), Vector3(.28,.55,.26), feu).rotation.z = -signe * .6
			# Cœur jaune de la flamme, sur le devant de la grande langue.
			forme("cone", FEU_COEUR, Vector3(-.01,.42,-.1), Vector3(.28,.48,.26), feu).rotation.z = .12
			for signe in [-1, 1]:
				forme("bulle", LAIT, Vector3(signe * .12,.03,-.27), Vector3(.15,.1,.06), feu)
				# Les deux pupilles regardent de côté.
				forme("bulle", SOMBRE, Vector3(signe * .12 + .035,.02,-.3), Vector3.ONE * .055, feu)
				# Sourcils froncés en V.
				forme("boite", SOMBRE, Vector3(signe * .12,.1,-.3), Vector3(.2,.045,.04), feu).rotation.z = signe * .5
			forme("boite", SOMBRE, Vector3(0,-.14,-.27), Vector3(.12,.03,.03), feu)
			pieces.append(jet_de_feu())
		"brulure":
			# Deux foyers bas sur les ailes arrière suivent le kart jusque dans les virages.
			var flammes := particules_feu()
			flammes.local_coords = true
			flammes.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS
			flammes.emission_points = PackedVector3Array([Vector3(-.57,.42,.71), Vector3(.57,.42,.71)])
			flammes.set_meta("indispensable", true)
			flammes.amount = 18
			flammes.lifetime = .42
			flammes.direction = Vector3(0,1,.25)
			flammes.spread = 12
			flammes.initial_velocity_min = .7
			flammes.initial_velocity_max = 1.6
			flammes.gravity = Vector3.UP
			flammes.scale_amount_min = .23
			flammes.scale_amount_max = .43
			flammes.color = Color(1,1,1,.62)
			# Quand un mur repousse la caméra, le feu disparaît avant de remplir sa vue.
			var matiere := (flammes.mesh as SphereMesh).material as StandardMaterial3D
			matiere.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
			matiere.distance_fade_min_distance = 1.4
			matiere.distance_fade_max_distance = 2.2
			add_child(flammes)
			flammes.emitting = true
			pieces.append(flammes)
			fumee(Vector3(0,1.3,0), Vector3.UP, Color("#5c5254"), 8)
		"caca":
			# Boule de caca en tortillon, avec des yeux. Origine au centre de la boule.
			var boule := Node3D.new()
			add_child(boule)
			pieces.append(boule)
			forme("bulle", CACA, Vector3(0,-.25,0), Vector3(1.0,.5,1.0), boule)
			forme("bulle", CACA_CLAIR, Vector3(0,.02,0), Vector3(.78,.42,.78), boule)
			forme("bulle", CACA, Vector3(0,.26,0), Vector3(.54,.34,.54), boule)
			forme("bulle", CACA_CLAIR, Vector3(.02,.45,0), Vector3(.26,.24,.26), boule)
			forme("capsule", CACA, Vector3(.1,.58,0), Vector3(.1,.2,.1), boule).rotation.z = -.8
			for signe in [-1, 1]:
				forme("bulle", LAIT, Vector3(signe * .15,.08,-.33), Vector3(.2,.22,.13), boule)
				forme("bulle", SOMBRE, Vector3(signe * .14,.07,-.4), Vector3.ONE * .09, boule)
			forme("bulle", SOMBRE, Vector3(0,-.19,-.46), Vector3(.3,.07,.08), boule)
			# Le lanceur seul voit son point de chute, sans noeud créé chez les adversaires.
			if cible_visible:
				marqueur_caca = preload("res://effets/zone_sol.gd").new(CACA_CLAIR)
				add_child(marqueur_caca)
				marqueur_caca.top_level = true
			gouttes = nuage("bulle", SOMBRE, 3)
			fumee(Vector3(0,-.2,0), Vector3.UP, CACA, 10)
		"mortier":
			# Mortier posé à l'arrière du kart, bouche vers l'avant et le ciel.
			var tube := Node3D.new()
			add_child(tube)
			pieces.append(tube)
			tube.position = Vector3(0,.95,.75)
			tube.rotation.x = -.45
			forme("boite", OLIVE.darkened(.3), Vector3(0,-.05,0), Vector3(.75,.12,.75), tube)
			forme("cylindre", OLIVE, Vector3(0,.45,0), Vector3(.42,.9,.42), tube)
			forme("cylindre", OLIVE.darkened(.4), Vector3(0,.88,0), Vector3(.52,.1,.52), tube)
			forme("cylindre", SOMBRE, Vector3(0,.91,0), Vector3(.32,.06,.32), tube)
			for i in 4:
				var bouffee := forme("bulle", Color("#d9cbb5"), Vector3(0,.95,0), Vector3.ZERO, tube)
				pieces.append(bouffee)
			etiquette("CACA BOUDIN !", CACA_CLAIR.lightened(.35), 2.5)
		"onde", "brouille":
			for teinte in [MENTHE, VIOLET]:
				if type == "onde":
					var cercle := preload("res://effets/zone_sol.gd").new(teinte)
					add_child(cercle)
					pieces.append(cercle)
				else:
					pieces.append(forme("anneau_son", teinte, Vector3.ZERO, Vector3.ONE))
			for i in (6 if type == "onde" else 3):
				var note := Label3D.new()
				note.font = POLICE
				note.text = "♪" if i % 2 == 0 else "♫"
				note.modulate = MENTHE if i % 2 == 0 else VIOLET
				note.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				note.font_size = 48
				note.outline_size = 11
				note.pixel_size = .014
				add_child(note)
				pieces.append(note)

func rongeur(parent: Node3D) -> void:
	forme("bulle", Color("#bd8157"), Vector3(0,-.05,.14), Vector3(.64,.53,.85), parent)
	forme("bulle", Color("#eab47a"), Vector3(0,.09,-.21), Vector3(.66,.53,.64), parent)
	forme("bulle", ROSE, Vector3(0,-.01,-.52), Vector3(.21,.14,.17), parent)
	forme("capsule", ROSE, Vector3(0,-.07,.62), Vector3(.115,.62,.115), parent).rotation.x = PI / 2
	for signe in [-1, 1]:
		forme("bulle", ROSE, Vector3(signe * .29,.28,-.14), Vector3(.26,.26,.18), parent)
		forme("bulle", SOMBRE, Vector3(signe * .17,.14,-.47), Vector3.ONE * .106, parent)
	forme("disque", LAIT, Vector3(0,.4,-.17), Vector3(.4,.26,.39), parent)
	for i in 3:
		forme("bulle", LAIT, Vector3((i - 1) * .15,.56,-.17), Vector3(.27,.29,.32), parent)

func fruit(parent: Node3D, lieu: Vector3, taille: float) -> void:
	if type == "pot_fraises":
		forme("bulle", FRAISE, lieu, Vector3(.42,.36,.42) * taille, parent)
		forme("cylindre", FEUILLE, lieu + Vector3(0,.17,0) * taille, Vector3(.34,.07,.34) * taille, parent)
	else:
		forme("bulle", POMME, lieu, Vector3(.46,.42,.46) * taille, parent)
		forme("boite", TIGE, lieu + Vector3(0,.25,0) * taille, Vector3(.06,.18,.06) * taille, parent)
		forme("bulle", FEUILLE, lieu + Vector3(.12,.27,0) * taille, Vector3(.24,.06,.12) * taille, parent)

func demarrer(parametres: Dictionary) -> void:
	duree = parametres.get("duree", duree)
	rayon = parametres.get("rayon", rayon)
	resultat = parametres.get("texte", "")
	cible_transfert = parametres.get("destination", position)
	origine_transfert = position
	hauteur_onde = parametres.get("hauteur_onde", .04)
	if type == "flaque":
		scale = Vector3(rayon / 2.5, 1, rayon / 2.5)
	if texte and not resultat.is_empty() and type != "aleatoire":
		texte.text = resultat

func configurer(parametres: Dictionary) -> void:
	couleur = parametres.get("couleur", couleur)
	cible_visible = parametres.get("cible_visible", false)

func fin() -> void:
	if type in ["lawin", "brulure"]:
		# Les dernières flammes finissent leur course.
		if type == "lawin":
			pieces[0].hide()
		(pieces[-1] as CPUParticles3D).emitting = false
		fondu = .5
		return
	if type == "carbo" and not points.is_empty():
		fondu = .42
		for enfant: Node in get_children():
			if enfant != traines:
				enfant.queue_free()
		return
	if laser_restant > 0:
		# Le tir qui élimine ou clôt l’effet reste visible jusqu’au bout.
		fondu = laser_restant
		return
	queue_free()

func _process(delta: float) -> void:
	age += delta
	laser_restant = maxf(0, laser_restant - delta)
	if fondu >= 0:
		fondu -= delta
		if fondu <= 0:
			queue_free()
		elif type == "drone":
			if is_instance_valid(porteur):
				position = porteur.position + Vector3.UP * 2.7
			animer({})
		else:
			sauce(fondu / .42)
		return
	animer({})

func actualiser(parametres: Dictionary) -> void:
	porteur = parametres.get("porteur")
	animer(parametres)

func animer(parametres: Dictionary) -> void:
	var t := clampf(age / maxf(.01, duree), 0, 1)
	match type:
		"sbire":
			pieces[0].position.y = .065 * sin(age * 20.0)
			pieces[0].rotation.z = .13 * sin(age * 20.0)
		"pot_fraises", "pot_pommes":
			pieces[0].rotation = Vector3(age * 9.0, age * 5.0, 0)
		"elastique":
			var lanceur: Node3D = parametres.get("lanceur")
			if lanceur:
				etirer(global_position + Vector3.UP * .8, lanceur.global_position + Vector3.UP * .8)
		"evanoui":
			for i in 3:
				var angle := age * 3.2 + i * TAU / 3
				pieces[i].position = Vector3(cos(angle) * .96, 1.7 + sin(angle * 2) * .16, sin(angle) * .8)
				pieces[i].rotation.y = age * 4
			var soupir := fposmod(age * .7, 1)
			texte.position.y = 2.2 + soupir * .9
			texte.scale = Vector3.ONE * (.7 + soupir * .6)
			texte.modulate.a = 1.0 - soupir * soupir
		"faaah":
			var cri := minf(1, age / .25)
			pieces[0].position.y = .12 * sin(age * 9)
			# Le crâne crie toujours vers la caméra, même celle qui suit le kart par derrière.
			var camera := get_viewport().get_camera_3d()
			var regard := camera.global_position if camera else global_position + global_basis.z
			regard.y = pieces[0].global_position.y
			if regard.distance_squared_to(pieces[0].global_position) > .01:
				pieces[0].look_at(regard)
			pieces[0].rotate_object_local(Vector3.BACK, .18 * sin(age * 13))
			pieces[0].scale = Vector3.ONE * (.4 + .6 * ease(cri, .4)) * (1 + .06 * sin(age * 40))
			pieces[1].rotation.x = -.55 * cri - .12 * sin(age * 30)
			texte.scale = Vector3.ONE * (.6 + .5 * cri + .12 * sin(age * 25))
			texte.position.y = .95 + .2 * cri
		"lawin":
			var allume := minf(1, age / .25)
			var feu := pieces[0]
			feu.position.y = 2.4 + .1 * sin(age * 7)
			var camera := get_viewport().get_camera_3d()
			var regard := camera.global_position if camera else global_position + global_basis.z
			regard.y = feu.global_position.y
			if regard.distance_squared_to(feu.global_position) > .01:
				feu.look_at(regard)
			feu.scale = Vector3(1, 1 + .1 * sin(age * 23), 1) * (.3 + .7 * ease(allume, .4))
			# Le feu sort de la bouche du pilote, quelle que soit sa taille.
			if is_instance_valid(porteur):
				var rig := porteur.get_node_or_null("KartRig")
				var tete: Node3D = rig.get("tete") if rig else null
				if tete:
					pieces[1].position = to_local(tete.global_position) + Vector3(0,-.08,-.3)
		"caca":
			# La boule regarde la caméra en se dandinant, comme le crâne FAAAH.
			var camera := get_viewport().get_camera_3d()
			var regard := camera.global_position if camera else global_position + global_basis.z
			regard.y = pieces[0].global_position.y
			if regard.distance_squared_to(pieces[0].global_position) > .01:
				pieces[0].look_at(regard)
			pieces[0].rotate_object_local(Vector3.BACK, .25 * sin(age * 9))
			pieces[0].scale = Vector3.ONE * 1.3 * (1 + .07 * sin(age * 17))
			if marqueur_caca and age >= prochain_point:
				prochain_point = age + .1
				marqueur_caca.call("actualiser", cible_transfert, rayon * (1.15 - .25 * t))
			for i in 3:
				var angle := age * (7 + i) + i * TAU / 3
				instance(gouttes, i, Vector3(cos(angle) * .95, .3 + .25 * sin(age * 11 + i), sin(angle) * .95), Vector3.ONE * .08)
		"mortier":
			var recul := exp(-age * 9)
			pieces[0].scale = Vector3(1 + .25 * recul, 1 - .3 * recul, 1 + .25 * recul) * minf(1, age / .06 + .4)
			var nuage_t := minf(1, age / .55)
			for i in 4:
				pieces[i + 1].position = Vector3(sin(i * 2.1) * .2 * nuage_t, .95 + nuage_t * (.5 + i * .3), cos(i * 2.1) * .2 * nuage_t)
				pieces[i + 1].scale = Vector3.ONE * (.3 + .6 * nuage_t) * (1 - nuage_t)
			texte.scale = Vector3.ONE * (.6 + .5 * minf(1, age / .15) + .1 * sin(age * 25))
			texte.modulate.a = 1.0 - smoothstep(.75, 1, t)
		"onde":
			if not parametres.has("rayon_onde"):
				return
			var portee := maxf(.01, float(parametres.rayon_onde))
			if age >= prochain_point:
				prochain_point = age + .05
				pieces[0].call("actualiser", global_position, portee, global_basis.y)
				pieces[1].call("actualiser", global_position, portee * .84, global_basis.y)
			for i in 6:
				var angle := i * TAU / 6 + .2 + age
				pieces[i + 2].position = Vector3(sin(angle) * portee * .91,
					.44 + .24 * sin(age * 8 + i), cos(angle) * portee * .91)
		"brouille":
			for i in 2:
				var largeur := .88 + i * .30 + sin(age * 11 + i) * .14
				pieces[i].scale = Vector3(largeur, .058, largeur)
				pieces[i].position.y = i * .19
			for i in 3:
				var angle := age * 4.0 + i * TAU / 3
				pieces[i + 2].position = Vector3(cos(angle) * .57,
					.32 + sin(angle * 2) * .14, sin(angle) * .57)
		"boost":
			for i in 9:
				var cycle := fposmod(age * .95 + i / 9.0, 1)
				var angle := i * 2.4 + age
				instance(gouttes, i, Vector3(cos(angle), .26 + cycle * 1.52, sin(angle) * 1.3), Vector3.ONE * (.13 + cycle * .18))
			for i in 6:
				var cycle := fposmod(age * 3 + i / 6.0, 1)
				instance(traines, i, Vector3((-1 if i % 2 else 1) * (1.13 + cycle * .32), .47 + (i % 3) * .17, .9 + cycle * 2.7), Vector3(.036,.035,.28 + cycle))
		"mine":
			if not visible:
				age_visible = age
			var approche := clampf((age - age_visible) / .23, 0, 1)
			pieces[0].rotation.y = .16 * sin(age * 3)
			pieces[0].scale = Vector3(1 + (1 - approche) * cos(age * 76) * .34, maxf(.1, approche), 1)
		"flaque":
			pieces[0].rotation.y = sin(age * 2) * .06
			for i in 10:
				var cycle := fposmod(age * .8 + i / 10.0, 1)
				var angle := i * 2.4
				instance(gouttes, i, Vector3(cos(angle) * 1.85, .09 + cycle * .43, sin(angle) * 1.5), Vector3.ONE * sin(cycle * PI) * .29)
		"commandes_folles":
			for i in 13:
				var angle := i * .63 + age * 4.4
				instance(gouttes, i, Vector3(cos(angle), 1.13 + i * .082, sin(angle)) * Vector3(.79,1,.79), Vector3.ONE * .16)
			for i in 10:
				var angle := i * TAU / 10
				var distance := minf(1, age * 2.5) * 1.8
				instance(traines, i, Vector3(cos(angle) * distance, maxf(0,age * (3 - age * 7)), sin(angle) * distance), Vector3.ONE * maxf(0, .28 - age * .43))
		"bras":
			if not parametres.has("longueur"):
				return
			var longueur := maxf(.8, float(parametres.longueur))
			for i in 2:
				var signe := -1 if i == 0 else 1
				var manche: Node3D = $MancheG if i == 0 else $MancheD
				var gant: Node3D = $GantG if i == 0 else $GantD
				manche.rotation.y = PI if i == 0 else 0.0
				manche.position.y = .86
				manche.scale.x = longueur - .16
				gant.rotation.y = manche.rotation.y
				gant.position = Vector3(signe * (longueur - .16), .86, 0)
			texte.scale = Vector3(1.0 + .48 * sin(minf(age, .9) * 8), 1.0 + .22 * sin(age * 12), 1)
		"paralyse":
			for i in 3:
				var angle := age * 5 + i * TAU / 3
				pieces[i].position = Vector3(cos(angle) * .96, 1.65 + sin(angle * 2) * .19, sin(angle) * .8)
		"ordres_remy":
			pieces[0].position = Vector3(.54, 1.35 + sin(age * 12) * .10, .51)
		"drone":
			for i in 4:
				pieces[i].rotation.y = age * (33 if i in [0,3] else -33)
			laser.visible = laser_restant > 0
			if laser.visible:
				tirer_laser(1 - laser_restant / DUREE_LASER)
		"carbo":
			if parametres.is_empty():
				return
			if age >= prochain_point:
				prochain_point = age + .063
				points.insert(0, global_position + global_basis.y * .032)
				orientations.push_front(preload("res://partie/pose_sol.gd").orientation(global_basis.y))
				if points.size() > 20:
					points.resize(20)
					orientations.resize(20)
				traines.multimesh.visible_instance_count = points.size()
				gouttes.multimesh.visible_instance_count = points.size() * 2
			sauce(1)
		"explosion", "elimination", "eclatement", "transfert", "reapparition":
			var onde := maxf(.06, rayon * 2.0 * ease(minf(1, t * 1.7), .38))
			if age >= prochain_point:
				prochain_point = age + .05
				pieces[0].call("actualiser", global_position + Vector3.UP * hauteur_onde, onde / 2)
			pieces[0].visible = t < .93
			var boule := maxf(.02, rayon * (.12 + 2.4 * t) * (1.0 - t))
			pieces[1].scale = Vector3.ONE * boule
			pieces[1].visible = t < .72
			if type == "explosion":
				pieces[2].visible = t < .2
				pieces[2].scale = Vector3.ONE * (boule + .49 * (1.0 - t * 5.0))
			for i in 14:
				var angle := i * TAU / 14
				var portee := rayon * t * (.45 + (i % 3) * .18)
				var hauteur := .1 + sin(t * PI) * (.8 + i % 4 * .22)
				instance(gouttes, i, Vector3(cos(angle) * portee, hauteur, sin(angle) * portee), Vector3.ONE * (.28 - t * .25), angle + age * 7)
			if type == "transfert":
				position = origine_transfert.lerp(cible_transfert, t)
		"degats":
			texte.position.y = 1.45 + t * 1.18
			texte.modulate.a = 1.0 - t * t
		"aleatoire":
			var cles := ICONES.keys()
			var choix: String = cles[int(age * 17) % cles.size()] if age < .48 else resultat
			texte.text = ICONES.get(choix, "◉")
			texte.scale = Vector3.ONE * (1 + sin(minf(1,age / .18) * PI) * .32)
			texte.modulate.a = 1.0 - smoothstep(.7,1,t)

## Élastique de confiture : il s'amincit quand il s'allonge.
func etirer(depart: Vector3, arrivee: Vector3) -> void:
	var lien := arrivee - depart
	var longueur := lien.length()
	if longueur < .1:
		return
	var largeur := .45 * clampf(5.0 / longueur, .4, 1.0)
	pieces[0].global_transform = Transform3D(Basis(Quaternion(Vector3.UP, lien / longueur))
		* Basis.from_scale(Vector3(largeur, longueur, largeur)), (depart + arrivee) / 2)
	for i in 16:
		var avance := i / 15.0
		var remous := sin(avance * PI) * sin(age * 30 + i * 1.7) * .16
		instance(traines, i, depart.lerp(arrivee, avance) + Vector3.UP * remous,
			Vector3.ONE * largeur * (1.5 + .5 * sin(i * 2.1 + age * 12)))

func sauce(opacite: float) -> void:
	for i in points.size():
		var largeur := .66 * (1.0 - i / 21.0) * opacite
		instance(traines, i, points[i], Vector3(largeur,.035,largeur * 1.28), 0, orientations[i])
		# La position du dépôt fixe le tirage pendant toute sa vie.
		var graine := hash(points[i])
		var angle := (graine & 255) * TAU / 256.0
		for j in 2:
			var sens := angle + j * 2.8
			var rayon := largeur * (.16 + ((graine >> (8 + 4*j)) & 15) * .007)
			var decalage := Vector3(cos(sens)*rayon, .017, sin(sens)*rayon)
			var taille := sqrt(largeur) * (.18 + .003 * ((graine >> (12 + 4*j)) & 15))
			instance(gouttes, i*2+j, points[i]+orientations[i]*(decalage+Vector3.UP*taille*.16),
				Vector3(1,.38,.66)*taille, sens + ((graine >> 16) & 7)*.4, orientations[i])

func salve() -> void:
	laser_restant = DUREE_LASER
	laser.show()
	tirer_laser(0)

func tirer_laser(t: float) -> void:
	var force := (1 - t * t) * (1 + .2 * sin(age * 90))
	pieces[4].scale = Vector3(.2 * force, 1, .2 * force)
	pieces[5].scale = Vector3(.5 * force, 1, .5 * force)
	pieces[6].scale = Vector3.ONE * .6 * force
	var onde := .4 + 2.8 * ease(t, .4)
	pieces[7].scale = Vector3(onde, .12 * (1 - t), onde)
	for i in 10:
		var angle := i * TAU / 10
		var portee := t * (1.1 + (i % 3) * .35)
		instance(gouttes, i, IMPACT_LASER + Vector3(cos(angle) * portee, sin(t * PI) * (.5 + i % 4 * .2), sin(angle) * portee),
			Vector3.ONE * .18 * (1 - t), angle + age * 7)

func etiquette(contenu: String, teinte: Color, hauteur: float) -> void:
	texte = Label3D.new()
	texte.font = POLICE
	texte.text = contenu
	texte.font_size = 56
	texte.outline_size = 14
	texte.pixel_size = .013
	texte.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	texte.modulate = teinte
	texte.position.y = hauteur
	add_child(texte)

static func maillage(genre: String, teinte: Color) -> PrimitiveMesh:
	var cle := genre + teinte.to_html()
	if maillages.has(cle):
		return maillages[cle]
	var mesh: PrimitiveMesh
	match genre:
		"eclat":
			var prisme := PrismMesh.new()
			prisme.size = Vector3(1.3,1.6,.24)
			mesh = prisme
		"capsule":
			var capsule := CapsuleMesh.new()
			capsule.radial_segments = 12
			capsule.rings = 4
			capsule.height = 1
			mesh = capsule
		"bague", "anneau_son":
			var anneau := TorusMesh.new()
			anneau.inner_radius = .47 if genre == "anneau_son" else .40
			anneau.outer_radius = .50
			anneau.rings = 40 if genre == "anneau_son" else 24
			anneau.ring_segments = 6
			mesh = anneau
		"cone":
			var cone := CylinderMesh.new()
			cone.top_radius = 0
			cone.bottom_radius = .5
			cone.height = 1
			cone.radial_segments = 16
			mesh = cone
		"disque", "cylindre":
			var disque := CylinderMesh.new()
			disque.height = 1
			disque.radial_segments = 24
			mesh = disque
		"bulle", "bouclier":
			var sph := SphereMesh.new()
			sph.radial_segments = 32 if genre == "bouclier" else 12
			sph.rings = 18 if genre == "bouclier" else 6
			mesh = sph
		_: mesh = BoxMesh.new()
	if genre in ["bouclier","glitch","anneau_son"]:
		var shader := ShaderMaterial.new()
		shader.shader = {"bouclier": BOUCLIER, "glitch": GLITCH, "anneau_son": ONDE}[genre]
		shader.set_shader_parameter("teinte", teinte)
		mesh.material = shader
	else:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = teinte
		if teinte.a < 1:
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if genre in ["bague","anneau_son","disque"] else BaseMaterial3D.SHADING_MODE_PER_PIXEL
		mesh.material = mat
	maillages[cle] = mesh
	return mesh

func forme(genre: String, teinte: Color, lieu: Vector3, taille: Vector3, parent: Node3D = null) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = maillage(genre, teinte if couleur == Color.WHITE else couleur)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(parent if parent else self).add_child(m)
	m.position = lieu
	m.scale = taille
	return m

func nuage(genre: String, teinte: Color, nombre: int) -> MultiMeshInstance3D:
	var lot := MultiMesh.new()
	lot.transform_format = MultiMesh.TRANSFORM_3D
	lot.mesh = maillage(genre, teinte if couleur == Color.WHITE else couleur)
	lot.instance_count = nombre
	var m := MultiMeshInstance3D.new()
	m.multimesh = lot
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	return m

func instance(lot: MultiMeshInstance3D, numero: int, lieu: Vector3, taille: Vector3, angle := 0.0, base := Basis.IDENTITY) -> void:
	lot.multimesh.set_instance_transform(numero, Transform3D(base * Basis(Vector3.UP, angle).scaled(taille), lieu))

## Jet de la Sauce Lawin, attaché au kart : il pivote avec lui, comme la zone de dégâts du serveur.
func jet_de_feu() -> CPUParticles3D:
	var p := particules_feu()
	p.local_coords = true
	p.position = Vector3(0,1.1,-.6)
	p.amount = 90
	p.lifetime = .5
	p.direction = Vector3.FORWARD
	p.spread = 11
	p.initial_velocity_min = 13
	p.initial_velocity_max = 17
	p.gravity = Vector3.UP * 3
	p.scale_amount_min = 1.1
	p.scale_amount_max = 1.7
	# Il montre la zone de dégâts : l’option sans particules le garde.
	p.set_meta("indispensable", true)
	add_child(p)
	p.emitting = true
	return p

## Boules de feu qui pâlissent, rougissent puis s'éteignent en fumée. À régler, puis ajouter.
func particules_feu() -> CPUParticles3D:
	var boule := SphereMesh.new()
	boule.radial_segments = 8
	boule.rings = 4
	boule.radius = .5
	boule.height = 1
	var matiere := StandardMaterial3D.new()
	matiere.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	matiere.vertex_color_use_as_albedo = true
	matiere.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	boule.material = matiere
	var p := CPUParticles3D.new()
	p.mesh = boule
	p.scale_amount_curve = Curve.new()
	p.scale_amount_curve.add_point(Vector2(0, .22))
	p.scale_amount_curve.add_point(Vector2(.5, .9))
	p.scale_amount_curve.add_point(Vector2(1, 1))
	p.color_ramp = Gradient.new()
	p.color_ramp.offsets = PackedFloat32Array(FEU_DEGRADE.map(func(point): return point[0]))
	p.color_ramp.colors = PackedColorArray(FEU_DEGRADE.map(func(point): return point[1]))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p

func fumee(lieu: Vector3, direction: Vector3, teinte: Color, nombre: int) -> void:
	var p := CPUParticles3D.new()
	p.mesh = maillage("bulle", teinte if couleur == Color.WHITE else couleur)
	p.position = lieu
	p.amount = nombre
	p.lifetime = .56
	p.preprocess = .18
	p.gravity = Vector3.UP * .95
	p.direction = direction
	p.spread = 36
	p.initial_velocity_min = .7
	p.initial_velocity_max = 2.4
	p.scale_amount_min = .19
	p.scale_amount_max = 1.36 if type == "boost" else .37
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.scale_amount_curve = Curve.new()
	p.scale_amount_curve.add_point(Vector2(0, .35))
	p.scale_amount_curve.add_point(Vector2(.55, 1))
	p.scale_amount_curve.add_point(Vector2(1, 0))
	add_child(p)
	p.emitting = true
