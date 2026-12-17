extends RefCounted
## Trace d'une course Speedrun humaine, enregistrée par le serveur qui simule
## le kart, puis rejouée par la revue du classement.
##
## On enregistre l'état du kart plutôt que les commandes : rejouer les commandes
## dépendrait de la physique exacte (machine, version, web) et dériverait.
## Un échantillon toutes les PAS étapes physiques (20 Hz), interpolé à la lecture.
##
## Format, en petit-boutiste : « GT », VERSION, PAS, puis TAILLE octets par échantillon :
##   0  position, 3 × float32
##  12  rotation, quaternion 4 × int16 (× 32767)
##  20  volant int8, 21 direction int8 (× 127), 22 gaz u8, 23 frein u8 (× 255)
##  24  drapeaux (DERAPE, DROITE, SOL, TURBO, MAINTENU, APPUI, VOL, FIGURE)
##  25  palier (bits 0-3) et REPLACE (bit 7) : le kart vient d'être replacé
##  26  points d'aura, 27 avancement de la figure (0 sans figure, 1 à 255)
## L'annuaire (salons/lobby.py) valide ce même en-tête et cette même taille.

const VERSION := 1
const PAS := 3
const TAILLE := 28
const ENTETE := 4
## Dix minutes : au-delà, le record est gardé sans trace.
const MAXIMUM := 12000

const DERAPE := 1
const DROITE := 2
const SOL := 4
const TURBO := 8
const MAINTENU := 16
const APPUI := 32
const VOL := 64
const FIGURE := 128
const REPLACE := 128

var octets := PackedByteArray([0x47, 0x54, VERSION, PAS])
var trop_longue := false
## Enregistrement : événements survenus entre deux échantillons.
var appui := false
var replace := false
## Lecture : dernier échantillon appliqué, pour les signaux du kart.
var _lu := -1
var _replace_vu := -1

static func route(piste: String, cc: int, pseudo: String, historique := false) -> String:
	var identite := pseudo.uri_encode().replace(".", "%2E")
	return "/trace?piste=%s&cylindree=%d&pseudo=%s&historique=%d" % [piste.uri_encode(), cc, identite, int(historique)]

func nombre() -> int:
	return (octets.size() - ENTETE) / TAILLE

## Trace reçue de l'annuaire, ou null si elle est illisible.
static func depuis(donnees: PackedByteArray) -> RefCounted:
	if donnees.size() <= ENTETE or (donnees.size() - ENTETE) % TAILLE != 0 or (donnees.size() - ENTETE) / TAILLE > MAXIMUM:
		return null
	if donnees[0] != 0x47 or donnees[1] != 0x54 or donnees[2] != VERSION or donnees[3] != PAS:
		return null
	var trace = new()
	trace.octets = donnees
	for i in trace.nombre():
		if not trace._position(i).is_finite():
			return null
	return trace

## Validation commune à la revue et au fantôme personnel.
static func decoder_course(donnees, piste: String, cc: int, pseudo: String) -> Dictionary:
	if not donnees is Dictionary or donnees.get("piste") != piste or donnees.get("pseudo") != pseudo:
		return {}
	if donnees.get("cylindree") != cc or not donnees.get("pilote") is String or not donnees.get("passages") is Array:
		return {}
	if not donnees.get("temps") is float and not donnees.get("temps") is int:
		return {}
	if not donnees.get("meilleur") is float and not donnees.get("meilleur") is int:
		return {}
	var precedent := 0
	var passages: Array[int] = []
	for temps in donnees.passages:
		if not (temps is float or temps is int) or temps <= precedent or temps > 2147483647:
			return {}
		precedent = int(temps)
		passages.append(precedent)
	if precedent == 0 or precedent != donnees.temps:
		return {}
	var trace = donnees.get("trace")
	if trace is String:
		if trace.length() > ceili((ENTETE + TAILLE * MAXIMUM) / 3.0) * 4:
			return {}
		trace = Marshalls.base64_to_raw(trace)
	if not trace is PackedByteArray or depuis(trace) == null:
		return {}
	var resultat: Dictionary = donnees.duplicate()
	resultat.trace = trace
	resultat.passages = passages
	resultat.temps = precedent
	resultat.meilleur = int(donnees.meilleur)
	resultat.livree = str(donnees.get("livree", "standard"))
	resultat.couleur = str(donnees.get("couleur", ""))
	return resultat

## Serveur, à chaque étape physique de la course : un appui ou un replacement
## entre deux échantillons reste visible dans le suivant.
func noter(kart: Kart) -> void:
	if kart.commandes and kart.commandes.derapage_appui:
		appui = true

## Serveur, toutes les PAS étapes depuis « Partez ! ».
func ajouter(kart: Kart) -> void:
	if trop_longue or nombre() >= MAXIMUM:
		trop_longue = true
		return
	var i := octets.size()
	octets.resize(i + TAILLE)
	var p := kart.global_position
	octets.encode_float(i, p.x)
	octets.encode_float(i + 4, p.y)
	octets.encode_float(i + 8, p.z)
	var q := kart.global_basis.orthonormalized().get_rotation_quaternion()
	var composantes := [q.x, q.y, q.z, q.w]
	for j in 4:
		octets.encode_s16(i + 12 + j * 2, roundi(clampf(composantes[j], -1.0, 1.0) * 32767.0))
	octets.encode_s8(i + 20, roundi(clampf(kart.volant, -1.0, 1.0) * 127.0))
	var c := kart.commandes
	if c:
		octets.encode_s8(i + 21, roundi(clampf(c.direction, -1.0, 1.0) * 127.0))
		octets.encode_u8(i + 22, roundi(clampf(c.gaz, 0.0, 1.0) * 255.0))
		octets.encode_u8(i + 23, roundi(clampf(c.frein, 0.0, 1.0) * 255.0))
	var drapeaux := 0
	if kart.derape:
		drapeaux |= DERAPE
	if kart.sens_derapage > 0:
		drapeaux |= DROITE
	if kart.au_sol:
		drapeaux |= SOL
	if kart.turbo_restant > 0.0:
		drapeaux |= TURBO
	if c and c.derapage:
		drapeaux |= MAINTENU
	if appui:
		drapeaux |= APPUI
	if kart.aura.en_vol:
		drapeaux |= VOL
	if kart.aura.en_vol and kart.aura.figure:
		drapeaux |= FIGURE
	octets.encode_u8(i + 24, drapeaux)
	octets.encode_u8(i + 25, clampi(kart.palier, 0, 15) | (REPLACE if replace else 0))
	octets.encode_u8(i + 26, roundi(clampf(kart.aura.points, 0.0, 100.0)))
	var avancement := 0
	if kart.aura.en_vol and kart.aura.figure:
		avancement = 1 + roundi(clampf(kart.aura.age / maxf(0.15, kart.aura.duree * 0.88), 0.0, 1.0) * 254.0)
	octets.encode_u8(i + 27, avancement)
	appui = false
	replace = false

func _position(n: int) -> Vector3:
	var i := ENTETE + n * TAILLE
	return Vector3(octets.decode_float(i), octets.decode_float(i + 4), octets.decode_float(i + 8))

func _rotation(n: int) -> Quaternion:
	var i := ENTETE + n * TAILLE + 12
	var q := Quaternion(octets.decode_s16(i) / 32767.0, octets.decode_s16(i + 2) / 32767.0,
		octets.decode_s16(i + 4) / 32767.0, octets.decode_s16(i + 6) / 32767.0)
	return q.normalized() if q.length_squared() > 0.0 else Quaternion.IDENTITY

func _octet(n: int, decalage: int) -> int:
	return octets[ENTETE + n * TAILLE + decalage]

func replace_a(n: int) -> bool:
	return n > 0 and n < nombre() and _octet(n, 25) & REPLACE != 0

## Pose le kart à l'étape « pas » depuis « Partez ! » et remplit ses commandes.
## Renvoie vrai quand le kart rejoint un point de replacement enregistré : la
## course doit alors replacer son suivi, comme lors de la course d'origine.
func appliquer(kart: Kart, pas: int, hz: int) -> bool:
	var n := nombre()
	if n == 0:
		return false
	var k := mini(pas / PAS, n - 1)
	var f := 0.0 if k == n - 1 else float(pas % PAS) / PAS
	if f > 0.0 and replace_a(k + 1):
		# Replacé entre deux échantillons : y sauter d'un coup, sans traverser la carte.
		k += 1
		f = 0.0
	var suivant := mini(k + 1, n - 1)
	if replace_a(suivant):
		f = 0.0
	var a := _position(k)
	var b := _position(suivant)
	var rotation := _rotation(k).slerp(_rotation(suivant), f)
	kart.global_transform = Transform3D(Basis(rotation), a.lerp(b, f))
	var replace_ici := replace_a(k) and k > _replace_vu
	if replace_ici:
		_replace_vu = k
	var nouveau := k != _lu
	if nouveau and (_lu < 0 or k < _lu or replace_ici):
		kart.reset_physics_interpolation()
	var vitesse := Vector3.ZERO if suivant == k or replace_a(suivant) else (b - a) * (float(hz) / PAS)
	kart.velocity = vitesse
	kart.vitesse_avant = vitesse.dot(-kart.global_basis.z)
	kart.vitesse_laterale = vitesse.dot(kart.global_basis.x)
	kart.volant = lerpf(_signe(k, 20), _signe(suivant, 20), f) / 127.0
	if not nouveau:
		if kart.commandes:
			kart.commandes.derapage_appui = false
		return replace_ici
	var drapeaux := _octet(k, 24)
	var palier := _octet(k, 25) & 15
	_signaler(kart, drapeaux, palier, k, hz)
	kart.derape = drapeaux & DERAPE != 0
	kart.sens_derapage = (1 if drapeaux & DROITE else -1) if kart.derape else 0
	kart.au_sol = drapeaux & SOL != 0
	kart.palier = palier
	kart.turbo_restant = 0.5 if drapeaux & TURBO else 0.0
	var c := kart.commandes
	if c:
		c.direction = _signe(k, 21) / 127.0
		c.gaz = _octet(k, 22) / 255.0
		c.frein = _octet(k, 23) / 255.0
		c.derapage = drapeaux & MAINTENU != 0
		c.derapage_appui = drapeaux & APPUI != 0
	kart.aura.points = _octet(k, 26)
	kart.aura.en_vol = drapeaux & VOL != 0
	kart.aura.figure = drapeaux & FIGURE != 0
	# rotation_figure() divise l'âge par max(0,15 ; durée × 0,88) : durée 1/0,88 donne l'avancement.
	kart.aura.duree = 1.0 / 0.88
	kart.aura.age = maxf(0, _octet(k, 27) - 1) / 254.0
	_lu = k
	return replace_ici

func _signe(n: int, decalage: int) -> int:
	var valeur := _octet(n, decalage)
	return valeur - 256 if valeur > 127 else valeur

## Signaux habituels du kart, pour les sons et les effets du visuel.
func _signaler(kart: Kart, drapeaux: int, palier: int, k: int, hz: int) -> void:
	if _lu < 0:
		return
	var derape := drapeaux & DERAPE != 0
	if derape and not kart.derape:
		kart.derapage_debut.emit(1 if drapeaux & DROITE else -1)
	elif derape and palier > kart.palier:
		kart.derapage_palier.emit(palier)
	elif kart.derape and not derape:
		kart.derapage_fin.emit(kart.palier)
	var turbo := drapeaux & TURBO != 0
	if turbo and kart.turbo_restant <= 0.0:
		kart.turbo_debut.emit(0.5)
	elif not turbo and kart.turbo_restant > 0.0:
		kart.turbo_fin.emit()
	# Le saut du dérapage seulement, pas chaque bosse qui décolle les roues.
	var sol := drapeaux & SOL != 0
	if drapeaux & APPUI and kart.au_sol:
		kart.saut.emit()
	if sol and not kart.au_sol and k > 0:
		# Vitesse de chute du dernier intervalle, comme la force du vrai kart.
		var chute := (_position(k - 1) - _position(k)).dot(kart.up_direction) * float(hz) / PAS
		kart.atterrissage.emit(maxf(0.0, chute))
