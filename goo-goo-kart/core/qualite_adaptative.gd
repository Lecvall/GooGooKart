## Qualité graphique adaptative : n'intervient que si la cadence chute pendant la partie.
## Sur une machine qui tient la fréquence de l'écran, le rendu reste celui de l'arène.
## Les options (Commandes.qualite) peuvent aussi imposer un niveau.
##
## Niveaux cumulés :
## 1. Ombres du soleil sur deux cascades au lieu de quatre, distance d'ombre réduite.
## 2. Plus aucune ombre dynamique.
## 3. Rendu 3D à 75 % de la définition (l'interface reste nette).
## 4. Rendu 3D à 50 % (seulement si imposé : l'automatique s'arrête au niveau 3).
##
## Une baisse exige deux fenêtres de 2 s consécutives trop lentes. Après 20 s fluides,
## le niveau précédent est retenté. S'il rechute aussitôt, l'attente avant le prochain
## essai double. Option : --qualite auto|haute|0..4 (haute = jamais de baisse).
extends Node

## Plus bas niveau atteint seul ; NIVEAU_IMPOSE_MAX seulement depuis les options.
const NIVEAU_MAX := 3
const NIVEAU_IMPOSE_MAX := 4
const FENETRE_US := 2000000
const ATTENTE_DEPART_US := 3000000
## Une image plus longue est un à-coup isolé (compilation, chargement), pas une cadence.
const ACCROC_MS := 250.0

var niveau := 0
var automatique := true
## Durée d'image visée selon l'écran, avant la limite d'images des options.
var cible_ecran_ms := 1000.0 / 60.0
var _debut_fenetre := 0
var _cumul_ms := 0.0
var _images := 0
var _lentes_consecutives := 0
var _precedent := 0
var _fluide_depuis := 0
var _attente_remontee_us := 20000000
var _remontee_a := 0
var _mode_3d_initial: Viewport.Scaling3DMode
var _echelle_3d_initiale: float
## Réglages d'origine des lumières, par instance.
var _lumieres := {}


func _ready() -> void:
	var vue := get_viewport()
	_mode_3d_initial = vue.scaling_3d_mode
	_echelle_3d_initiale = vue.scaling_3d_scale
	_lire_options()
	var args := OS.get_cmdline_user_args()
	var indice := args.find("--qualite")
	if indice >= 0 and indice + 1 < args.size():
		var choix := args[indice + 1]
		if choix == "haute":
			automatique = false
			niveau = 0
		elif choix == "auto":
			automatique = true
			niveau = 0
		elif choix.is_valid_int():
			automatique = false
			niveau = clampi(choix.to_int(), 0, NIVEAU_IMPOSE_MAX)
	# Un écran à 50 ou 30 Hz plafonne la cadence sans que la machine peine.
	var frequence := DisplayServer.screen_get_refresh_rate()
	if frequence > 1.0:
		cible_ecran_ms = 1000.0 / minf(frequence, 60.0)
	Commandes.graphismes_changes.connect(_options_changees)
	get_parent().child_entered_tree.connect(func(noeud: Node):
		# Le client réseau peut recevoir la piste après la création de Qualite.
		if noeud == _carte():
			_lumieres.clear()
			appliquer.call_deferred())
	appliquer()


func _lire_options() -> void:
	automatique = Commandes.qualite < 0
	niveau = 0 if automatique else clampi(Commandes.qualite, 0, NIVEAU_IMPOSE_MAX)


func _options_changees() -> void:
	_lire_options()
	# L'automatique repart de zéro, avec ses attentes d'origine.
	_precedent = 0
	_debut_fenetre = 0
	_remontee_a = 0
	_cumul_ms = 0.0
	_images = 0
	_lentes_consecutives = 0
	_attente_remontee_us = 20000000
	appliquer()


## Une limite d'images choisie dans les options n'est pas un signe de lenteur.
func _cible_ms() -> float:
	if Engine.max_fps > 0:
		return maxf(cible_ecran_ms, 1000.0 / Engine.max_fps)
	return cible_ecran_ms


func _exit_tree() -> void:
	if niveau >= 3:
		var vue := get_viewport()
		vue.scaling_3d_mode = _mode_3d_initial
		vue.scaling_3d_scale = _echelle_3d_initiale


func _process(_delta: float) -> void:
	if not automatique:
		return
	var instant := Time.get_ticks_usec()
	var partie := get_parent()
	if partie.get("phase") != "en_cours":
		_debut_fenetre = 0
		_precedent = 0
		_cumul_ms = 0.0
		_images = 0
		_lentes_consecutives = 0
		_remontee_a = 0
		return
	if _precedent == 0 or _debut_fenetre == 0:
		_precedent = instant
		_debut_fenetre = instant + ATTENTE_DEPART_US
		_fluide_depuis = instant
		return
	var duree_ms := (instant - _precedent) / 1000.0
	_precedent = instant
	if instant < _debut_fenetre or duree_ms > ACCROC_MS:
		return
	_cumul_ms += duree_ms
	_images += 1
	if instant - _debut_fenetre < FENETRE_US:
		return
	var moyenne := _cumul_ms / maxi(_images, 1)
	_debut_fenetre = instant
	_cumul_ms = 0.0
	_images = 0
	if moyenne > _cible_ms() * 1.2:
		_lentes_consecutives += 1
		_fluide_depuis = instant
		# Une rechute juste après une remontée : attendre plus longtemps avant de réessayer.
		if _remontee_a and instant - _remontee_a < 6000000:
			_attente_remontee_us = mini(_attente_remontee_us * 2, 160000000)
			_remontee_a = 0
			_changer(niveau + 1)
		elif _lentes_consecutives >= 2 and niveau < NIVEAU_MAX:
			_changer(niveau + 1)
	else:
		_lentes_consecutives = 0
		if niveau > 0 and instant - _fluide_depuis >= _attente_remontee_us:
			_remontee_a = instant
			_fluide_depuis = instant
			_changer(niveau - 1)


func _changer(nouveau: int) -> void:
	_lentes_consecutives = 0
	niveau = clampi(nouveau, 0, NIVEAU_MAX)
	if get_parent().get("journal"):
		print("Qualité adaptative : niveau ", niveau)
	appliquer()


func _carte() -> Node:
	# Course.configurer remplace Arene par un Path3D dont le nom dépend du circuit.
	var course = get_parent().get("course")
	return course.piste if course else get_parent().get_node_or_null("Arene")


func appliquer() -> void:
	var carte := _carte()
	if carte:
		for lumiere: Light3D in carte.find_children("*", "Light3D", true, false):
			if not _lumieres.has(lumiere):
				_lumieres[lumiere] = [lumiere.shadow_enabled, lumiere.get("directional_shadow_mode"),
					lumiere.get("directional_shadow_max_distance")]
			var origine: Array = _lumieres[lumiere]
			lumiere.shadow_enabled = origine[0] and niveau < 2
			if lumiere is DirectionalLight3D:
				var soleil := lumiere as DirectionalLight3D
				soleil.directional_shadow_mode = origine[1]
				soleil.directional_shadow_max_distance = origine[2]
				if niveau >= 1:
					if origine[1] == DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS:
						soleil.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
					soleil.directional_shadow_max_distance = minf(origine[2], 60.0)
	var vue := get_viewport()
	vue.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR if niveau >= 3 else _mode_3d_initial
	vue.scaling_3d_scale = minf(_echelle_3d_initiale, 0.5 if niveau >= 4 else 0.75) if niveau >= 3 else _echelle_3d_initiale
