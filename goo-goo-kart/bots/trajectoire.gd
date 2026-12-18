extends Resource
## Parcours physique homologué : une pose exacte par pas de 1/60 s.
## Aucun temps serveur n'est attribué par ce lecteur : la course mesure les portes.
## 144 octets/pas : Transform3D (48), vitesse (12), avant/latéral/volant (12),
## approche (12), direction/gaz/frein (12), turbo (4), aura points/âge/durée (12),
## normale (12), flags u16/palier u8/message u8 (4), retour/charge/pente/impact (16).
const VERSION := 1
const TAILLE := 144
const MAX_PAS := 36001
const CIRCUITS := ["hmigo", "blocus_2", "alpinus", "voie_lardon", "aleatoire", "empire"]
const MEDAILLES := ["diamant", "or", "argent", "bronze"]
const DERAPE := 1
const DROITE := 2
const SOL := 4
const MAINTENU := 8
const APPUI := 16
const OBJET := 32
const RETOUR := 64
const VOL := 128
const FIGURE := 256
const ANNEAU := 512
const HORS_PISTE := 1024
const PARALYSE := 2048
const EVANOUI := 4096
const INVERSE := 8192
const SAUT := 16384
const ATTERRISSAGE := 32768
@export var version := VERSION
@export var circuit := ""
@export var cc := 1000
@export var medaille := ""
@export var hz := 60
@export var tours := 0
@export var portes_par_tour := 0
@export var case_depart := 0
@export var duree_pas := 0
@export var passages_pas := PackedInt32Array()
@export var portes_pas := PackedInt32Array()
@export var empreinte_piste := ""
@export var provenance := {}
@export var messages := PackedStringArray([""])
@export var donnees := PackedByteArray()
@export var sha256 := ""
var _lu := -1

static func cylindrees(piste: String) -> Array:
	if piste not in CIRCUITS:
		return []
	return [1000] if piste == "empire" else [300, 500, 1000]

static func chemin(piste: String, cylindree: int, niveau: String) -> String:
	return "res://bots/trajectoires/%s_%d_%s.res" % [piste, cylindree, niveau]

static func charger(piste: String, cylindree: int, niveau: String) -> Resource:
	if cylindree not in cylindrees(piste) or niveau not in MEDAILLES:
		return null
	if not is_equal_approx(float(Engine.physics_ticks_per_second), 60.0 * Engine.time_scale):
		return null
	var fichier := chemin(piste, cylindree, niveau)
	if not ResourceLoader.exists(fichier):
		return null
	var trace = load(fichier)
	if not trace or trace.get_script() != load("res://bots/trajectoire.gd"):
		return null
	if trace.circuit != piste or trace.cc != cylindree or trace.medaille != niveau or not trace.valider():
		return null
	var copie: Resource = trace.duplicate()
	copie._lu = -1
	return copie

static func empreinte(octets: PackedByteArray) -> String:
	var contexte := HashingContext.new()
	contexte.start(HashingContext.HASH_SHA256)
	contexte.update(octets)
	return contexte.finish().hex_encode()

## Empreinte de valeurs en mémoire, identique avec les scènes texte ou exportées.
## Inclut courbe, grille, portes, collisions et paramètres des zones du décor.
static func geometrie(piste: Node3D) -> String:
	var courbe: Curve3D = piste.get("curve")
	if not courbe:
		return ""
	var valeurs: Array = [piste.global_transform, courbe.bake_interval, courbe.up_vector_enabled]
	for i in courbe.point_count:
		valeurs.append([courbe.get_point_position(i), courbe.get_point_in(i), courbe.get_point_out(i), courbe.get_point_tilt(i)])
	for nom in ["tours", "largeur", "espacement", "marge_replacement", "rangees", "ancrages_portes", "gravite_piste", "distances"]:
		valeurs.append([nom, piste.get(nom)])
	for nom in ["grille", "portes"]:
		var points: Array = []
		for point: Node3D in piste.get(nom):
			var t := point.global_transform
			if piste.get("gravite_piste"):
				# Les repères calculés varient de quelques micromètres entre Web et natif.
				points.append([Vector3i((t.basis.x * 1000).round()), Vector3i((t.basis.y * 1000).round()), Vector3i((t.basis.z * 1000).round()), Vector3i((t.origin * 1000).round())])
			else:
				points.append(t)
		valeurs.append([nom, points])
	_geometrie_noeud(piste, piste, valeurs)
	return empreinte(var_to_bytes(valeurs))

static func _geometrie_noeud(noeud: Node, origine: Node, valeurs: Array) -> void:
	# Les tabliers mobiles ne sont pas dans le même état lors d'une relance.
	# Conserver leur topologie et leurs formes, sans leur pose instantanée.
	var mobile := false
	var ancetre: Node = noeud
	while ancetre and ancetre != origine:
		mobile = mobile or ancetre is AnimatableBody3D
		ancetre = ancetre.get_parent()
	if noeud is CollisionShape3D and noeud.shape:
		var proprietes := {}
		for p: Dictionary in noeud.shape.get_property_list():
			if int(p.usage) & PROPERTY_USAGE_STORAGE and p.name not in ["resource_name", "resource_local_to_scene", "script"]:
				var v: Variant = noeud.shape.get(p.name)
				if not v is Object and not str(p.name).begins_with("metadata/"):
					proprietes[p.name] = v
		valeurs.append([Transform3D.IDENTITY if mobile else noeud.global_transform, noeud.disabled, noeud.shape.get_class(), proprietes])
	if noeud is CollisionPolygon3D:
		valeurs.append([Transform3D.IDENTITY if mobile else noeud.global_transform, noeud.polygon, noeud.depth, noeud.disabled])
	if noeud is Area3D:
		var parametres := {}
		for p: Dictionary in noeud.get_property_list():
			if int(p.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE and int(p.usage) & PROPERTY_USAGE_EDITOR:
				var v: Variant = noeud.get(p.name)
				if not v is Object:
					parametres[p.name] = v
		valeurs.append([Transform3D.IDENTITY if mobile else noeud.global_transform, noeud.collision_layer, noeud.collision_mask, parametres])
	for enfant: Node in noeud.get_children():
		_geometrie_noeud(enfant, origine, valeurs)

func compatible(piste: Node3D, nombre_tours: int) -> bool:
	return nombre_tours == tours and piste.scene_file_path == "res://modes/course/%s/%s.tscn" % [circuit, circuit] and geometrie(piste) == empreinte_piste

func nombre_pas() -> int:
	return donnees.size() / TAILLE

func valider() -> bool:
	if version != VERSION or hz != 60 or cc not in cylindrees(circuit) or medaille not in MEDAILLES or case_depart != 0:
		return false
	if donnees.size() % TAILLE != 0 or nombre_pas() < 2 or nombre_pas() > MAX_PAS or duree_pas != nombre_pas() - 1:
		return false
	if tours < 1 or tours > 99 or portes_par_tour < 2 or passages_pas.size() != tours or portes_pas.size() != tours * portes_par_tour:
		return false
	if passages_pas[-1] != duree_pas or portes_pas[-1] != duree_pas or empreinte_piste.length() != 64 or sha256 != empreinte(donnees):
		return false
	if not provenance.get("valide_physique", false) or provenance.get("replacements_avant_arrivee", -1) != 0 or provenance.get("portes_controlees", -1) != portes_pas.size():
		return false
	var precedent := -1
	for pas in portes_pas:
		if pas <= precedent or pas > duree_pas:
			return false
		precedent = pas
	for i in tours:
		if passages_pas[i] != portes_pas[(i + 1) * portes_par_tour - 1]:
			return false
	if messages.is_empty() or messages.size() > 256:
		return false
	for message: String in messages:
		if message.length() > 160:
			return false
	for n in nombre_pas():
		var i := n * TAILLE
		for decalage in range(0, 124, 4):
			var f := donnees.decode_float(i + decalage)
			if not is_finite(f) or absf(f) > 1000000.0:
				return false
		for decalage in [128, 132, 136, 140]:
			if not is_finite(donnees.decode_float(i + decalage)):
				return false
		if absf(donnees.decode_float(i + 84)) > 1.00001 or donnees.decode_float(i + 88) < 0 or donnees.decode_float(i + 88) > 1.00001 or donnees.decode_float(i + 92) < 0 or donnees.decode_float(i + 92) > 1.00001:
			return false
		if donnees.decode_float(i + 100) < 0 or donnees.decode_float(i + 100) > 100.001 or donnees.decode_float(i + 104) < 0 or donnees.decode_float(i + 108) <= 0:
			return false
		if donnees[i + 126] > 15 or donnees[i + 127] >= messages.size():
			return false
		if _vecteur(i + 48).length() > 1000 or absf(donnees.decode_float(i + 68)) > 1.00001:
			return false
		if donnees.decode_float(i + 96) < 0 or donnees.decode_float(i + 96) > 60 or donnees.decode_float(i + 128) < 0 or donnees.decode_float(i + 128) > 60 or donnees.decode_float(i + 132) < 0 or donnees.decode_float(i + 132) > 10000 or donnees.decode_float(i + 140) < 0:
			return false
		var normale := _vecteur(i + 112)
		if absf(normale.length_squared() - 1.0) > 0.02:
			return false
		var repere := _transform(i)
		if absf(repere.basis.determinant() - 1.0) > 0.02:
			return false
		for axe in 3:
			if absf(repere.basis[axe].length_squared() - 1.0) > 0.02 or absf(repere.basis[axe].dot(repere.basis[(axe + 1) % 3])) > 0.02:
				return false
	return _vecteur(48).length() < 0.0001

static func _ecrire_vecteur(octets: PackedByteArray, i: int, v: Vector3) -> void:
	octets.encode_float(i, v.x)
	octets.encode_float(i + 4, v.y)
	octets.encode_float(i + 8, v.z)

func ajouter(kart: Kart, saut := false, impact := -1.0) -> void:
	var i := donnees.size()
	donnees.resize(i + TAILLE)
	var t := kart.global_transform
	for j in 3:
		_ecrire_vecteur(donnees, i + j * 12, t.basis[j])
	_ecrire_vecteur(donnees, i + 36, t.origin)
	_ecrire_vecteur(donnees, i + 48, kart.velocity)
	donnees.encode_float(i + 60, kart.vitesse_avant)
	donnees.encode_float(i + 64, kart.vitesse_laterale)
	donnees.encode_float(i + 68, kart.volant)
	_ecrire_vecteur(donnees, i + 72, kart.vitesse_approche)
	var c: KartInput = kart.commandes
	donnees.encode_float(i + 84, c.direction if c else 0.0)
	donnees.encode_float(i + 88, c.gaz if c else 0.0)
	donnees.encode_float(i + 92, c.frein if c else 0.0)
	donnees.encode_float(i + 96, kart.turbo_restant)
	donnees.encode_float(i + 100, kart.aura.points)
	donnees.encode_float(i + 104, kart.aura.age)
	donnees.encode_float(i + 108, kart.aura.duree)
	_ecrire_vecteur(donnees, i + 112, kart.normale_sol)
	var flags := 0
	var conditions := [kart.derape, kart.sens_derapage > 0, kart.au_sol, c != null and c.derapage, c != null and c.derapage_appui,
		c != null and c.objet_appui, c != null and c.retour_appui, kart.aura.en_vol, kart.aura.figure, kart.aura.anneau,
		kart.hors_piste, kart.paralyse, kart.evanoui, kart.inverse, saut, impact >= 0]
	for j in conditions.size():
		if conditions[j]:
			flags |= 1 << j
	donnees.encode_u16(i + 124, flags)
	donnees[i + 126] = clampi(kart.palier, 0, 15)
	if kart.aura.message not in messages:
		messages.append(kart.aura.message)
	donnees[i + 127] = messages.find(kart.aura.message)
	donnees.encode_float(i + 128, kart.aura.retour)
	donnees.encode_float(i + 132, kart.charge)
	donnees.encode_float(i + 136, kart.descente)
	donnees.encode_float(i + 140, maxf(impact, 0))
	duree_pas = nombre_pas() - 1

func _vecteur(i: int) -> Vector3:
	return Vector3(donnees.decode_float(i), donnees.decode_float(i + 4), donnees.decode_float(i + 8))

func _transform(i: int) -> Transform3D:
	return Transform3D(Basis(_vecteur(i), _vecteur(i + 12), _vecteur(i + 24)), _vecteur(i + 36))

func appliquer(kart: Kart, pas: int) -> void:
	if donnees.is_empty():
		return
	var n := clampi(pas, 0, nombre_pas() - 1)
	var i := n * TAILLE
	var flags := donnees.decode_u16(i + 124)
	var palier: int = donnees[i + 126]
	var nouveau := n != _lu
	if nouveau and _lu >= 0 and n > _lu:
		if flags & SAUT:
			kart.saut.emit()
		if flags & ATTERRISSAGE:
			kart.atterrissage.emit(donnees.decode_float(i + 140))
		if flags & DERAPE and not kart.derape:
			kart.derapage_debut.emit(1 if flags & DROITE else -1)
		elif flags & DERAPE and palier > kart.palier:
			kart.derapage_palier.emit(palier)
		elif kart.derape and not flags & DERAPE:
			kart.derapage_fin.emit(kart.palier)
		if donnees.decode_float(i + 96) > 0 and kart.turbo_restant <= 0:
			kart.turbo_debut.emit(donnees.decode_float(i + 96))
		elif donnees.decode_float(i + 96) <= 0 and kart.turbo_restant > 0:
			kart.turbo_fin.emit()
	kart.global_transform = _transform(i)
	kart.velocity = _vecteur(i + 48)
	kart.vitesse_avant = donnees.decode_float(i + 60)
	kart.vitesse_laterale = donnees.decode_float(i + 64)
	kart.volant = donnees.decode_float(i + 68)
	kart.vitesse_approche = _vecteur(i + 72)
	kart.turbo_restant = donnees.decode_float(i + 96)
	kart.normale_sol = _vecteur(i + 112)
	kart.derape = flags & DERAPE != 0
	kart.sens_derapage = (1 if flags & DROITE else -1) if kart.derape else 0
	kart.au_sol = flags & SOL != 0
	kart.hors_piste = flags & HORS_PISTE != 0
	kart.paralyse = flags & PARALYSE != 0
	kart.evanoui = flags & EVANOUI != 0
	kart.inverse = flags & INVERSE != 0
	kart.palier = palier
	kart.charge = donnees.decode_float(i + 132)
	kart.descente = donnees.decode_float(i + 136)
	if kart.commandes:
		kart.commandes.direction = donnees.decode_float(i + 84)
		kart.commandes.gaz = donnees.decode_float(i + 88)
		kart.commandes.frein = donnees.decode_float(i + 92)
		kart.commandes.derapage = flags & MAINTENU != 0
		kart.commandes.derapage_appui = nouveau and flags & APPUI != 0
		kart.commandes.objet_appui = nouveau and flags & OBJET != 0
		kart.commandes.retour_appui = nouveau and flags & RETOUR != 0
	kart.aura.points = donnees.decode_float(i + 100)
	kart.aura.age = donnees.decode_float(i + 104)
	kart.aura.duree = donnees.decode_float(i + 108)
	kart.aura.en_vol = flags & VOL != 0
	kart.aura.figure = flags & FIGURE != 0
	kart.aura.anneau = flags & ANNEAU != 0
	kart.aura.retour = donnees.decode_float(i + 128)
	kart.aura.message = messages[donnees[i + 127]]
	if nouveau and (_lu < 0 or n < _lu or n > _lu + 1):
		kart.reset_physics_interpolation()
	_lu = n
