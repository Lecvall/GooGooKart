extends RefCounted

const SCENES := {
	"jet_vomi": preload("res://effets/googoo_jet.tscn"),
	"bouteille": preload("res://effets/bouteille_missile.tscn"),
	"bulles": preload("res://effets/bulles_eau.tscn"),
	"sbire": preload("res://effets/vinaigre_sbire.tscn"),
	"onde": preload("res://effets/dj_onde.tscn"),
	"brouille": preload("res://effets/dj_brouille.tscn"),
	"boost": preload("res://effets/eau_gazeuse.tscn"),
	"bouclier": preload("res://effets/bouclier.tscn"),
	"frappe": preload("res://effets/bouclier_frappe.tscn"),
	"mine": preload("res://effets/mine_glitch.tscn"),
	"flaque": preload("res://effets/googoo_flaque.tscn"),
	"commandes_folles": preload("res://effets/googoo_spirale.tscn"),
	"bras": preload("res://effets/hmigo_bras.tscn"),
	"paralyse": preload("res://effets/paralysie.tscn"),
	"missile": preload("res://effets/remy_projectile.tscn"),
	"ordres_remy": preload("res://effets/remy_perche.tscn"),
	"drone": preload("res://effets/margeniol_drone.tscn"),
	"carbo": preload("res://effets/carbo_glissade.tscn"),
	"knacki": preload("res://effets/knacki_projectile.tscn"),
	"explosion": preload("res://effets/knacki_explosion.tscn"),
	"eclatement": preload("res://effets/bouclier_eclatement.tscn"),
	"elimination": preload("res://effets/kart_explosion.tscn"),
	"degats": preload("res://effets/kart_degats.tscn"),
	"aleatoire": preload("res://effets/aleatoire_tirage.tscn"),
	"transfert": preload("res://effets/margeniol_transfert.tscn"),
	"reapparition": preload("res://effets/kart_reapparition.tscn"),
	"pot_fraises": preload("res://effets/confiture_fraises.tscn"),
	"pot_pommes": preload("res://effets/confiture_pommes.tscn"),
	"elastique": preload("res://effets/fraises_elastique.tscn"),
	"evanoui": preload("res://effets/pommes_evanoui.tscn"),
	"faaah": preload("res://effets/crane_faaah.tscn"),
	"lawin": preload("res://effets/sauce_lawin.tscn"),
	"brulure": preload("res://effets/lawin_brulure.tscn"),
	"mortier": preload("res://effets/caca_mortier.tscn"),
	"caca": preload("res://effets/caca_boule.tscn"),
}
## Sommet de la cloche des boules de caca, au-dessus du plus haut de ses deux bouts.
const HAUTEUR_CACA := 6.0
const BROUILLAGE_ECRAN := preload("res://effets/dj_brouille_ecran.tscn")
const ECRANS := [
	preload("res://effets/mine_ecran.tscn"),
	preload("res://effets/popup.tscn"),
	preload("res://effets/aleatoire_hud.tscn"),
	preload("res://effets/kart_flash.tscn"),
	preload("res://effets/pommes_ecran.tscn"),
]

static func position_caca(depart: Vector3, destination: Vector3, u: float) -> Vector3:
	var trajet := destination - depart
	var hauteur := clampf(Vector2(trajet.x, trajet.z).length() * .3, 2, HAUTEUR_CACA)
	var sommet := maxf(0, trajet.y) + hauteur
	return depart + trajet * u + Vector3.UP * 4 * sommet * u * (1 - u)

func creer(type: String) -> Node3D:
	if not SCENES.has(type):
		return null
	# Le serveur conserve la position des projectiles et les scénarios lisent la visibilité des mines.
	if DisplayServer.get_name() == "headless":
		return Node3D.new() if type in ["knacki", "mine"] else null
	return SCENES[type].instantiate()

func lancer(parent: Node, type: String, pos: Vector3, parametres: Dictionary) -> Node3D:
	var visuel := creer({"danse": "brouille", "leve_pied": "ordres_remy"}.get(type, type))
	if visuel:
		visuel.set_meta("effet_visuel", type)
		if visuel.has_method("configurer"):
			visuel.call("configurer", parametres)
		visuel.position = pos
		visuel.basis = parametres.get("orientation", Basis.IDENTITY)
		parent.add_child(visuel)
		commencer(visuel, parametres)
	return visuel

func commencer(visuel: Node3D, parametres: Dictionary) -> void:
	if visuel.has_method("demarrer"):
		visuel.call("demarrer", parametres)
	if parametres.get("temporaire", false):
		# Le minuteur survit à la partie (retour au menu) : référence faible au visuel.
		var ref: WeakRef = weakref(visuel)
		visuel.get_tree().create_timer(parametres.duree).timeout.connect(
			func():
				var actuel: Node3D = ref.get_ref()
				if actuel:
					arreter(actuel))

func arreter(visuel: Node3D) -> void:
	if visuel.has_method("fin"):
		visuel.call("fin")
	else:
		visuel.queue_free()

func flash_salve(drone: Node3D) -> void:
	if drone.has_method("salve"):
		drone.call("salve")

func placer(e: Dictionary, cible: Kart, local: Kart, longueur: float, distance_mine: float, rayon_onde := 0.0, lanceur: Kart = null) -> void:
	var v: Node3D = e.visuel
	v.position = e.position
	if e.type in ["mine", "flaque"]:
		var surface: Dictionary = e.get("pose_sol", {})
		v.basis = preload("res://partie/pose_sol.gd").orientation(surface.get("normale", Vector3.UP))
		if e.type == "flaque":
			var taille: float = surface.get("rayon", 2.5) / 2.5
			v.scale = Vector3(taille, 1, taille)
	elif cible and e.ulti_course:
		v.basis = cible.global_basis
	elif cible:
		v.rotation.y = cible.rotation.y
	match e.type:
		"sbire":
			v.position = e.position_affichee
			if e.ulti_course:
				var avant: Vector3 = e.direction.slide(e.pose_sol.normale)
				if not avant.is_zero_approx():
					v.basis = Basis.looking_at(avant, e.pose_sol.normale)
			else:
				v.rotation.y = atan2(-e.direction.x, -e.direction.z)
		"onde":
			v.position += v.basis.y * .14
		"danse":
			v.position += v.basis.y * (2.15 + .1 * sin(e.age * 8))
		"brouille":
			v.position.y += 2.15 + .1 * sin(e.age * 8)
		"mine":
			v.visible = local != null and (local == cible or local.position.distance_to(v.position) <= distance_mine)
		"missile":
			var haut: Vector3 = e.pose_sol.get("normale", Vector3.UP)
			v.position = e.position_affichee if e.ulti_course else e.position
			v.position += haut * .48
			var direction: Vector3 = e.direction.slide(haut)
			if not direction.is_zero_approx():
				v.basis = Basis.looking_at(direction, haut)
		"faaah":
			v.position.y += 2.3
		"bouteille":
			var u := clampf(e.age / maxf(.01, e.age + e.restant), 0, 1)
			v.position = e.position + e.direction * u * u
		"caca":
			# Le vol est connu d'avance : chacun le recalcule sans message du serveur.
			var u := clampf(e.age / maxf(.01, e.age + e.restant), 0, 1)
			v.position = position_caca(e.position, e.position + e.direction, u)
		"drone":
			v.position.y += 2.7 + .14 * sin(e.age * 6)
	if v.has_method("actualiser"):
		v.call("actualiser", {"longueur": longueur, "restant": e.restant, "rayon_onde": rayon_onde, "porteur": cible, "lanceur": lanceur})

func creer_indicateur_brouille() -> CanvasLayer:
	return BROUILLAGE_ECRAN.instantiate()

## Même initialisation qu’en jeu, y compris les variantes Course. « danse » et
## « leve_pied » reprennent les scènes « brouille » et « ordres_remy » via lancer.
func prechauffer(vue: SubViewport) -> Node3D:
	var place := 0
	var drone: Node3D
	for type: String in SCENES:
		var pos := Vector3((place % 6 - 2.5) * 3, (floori(place / 6.0) - 2.5) * 3, 0)
		var forme := lancer(vue, type, pos, {"longueur": 2.0, "rayon": 1.2,
			"destination": pos + Vector3.RIGHT, "marque_course": true, "cible_visible": true})
		place += 1
		if type == "drone":
			drone = forme
			flash_salve(drone)
		if forme.has_method("actualiser"):
			forme.call("actualiser", {"longueur": 2.0, "rayon_onde": 1.2})
		if place % 4 == 0:
			await RenderingServer.frame_post_draw
			if not is_instance_valid(vue):
				return null
	for scene in ECRANS:
		vue.add_child(scene.instantiate())
	await RenderingServer.frame_post_draw
	if not is_instance_valid(vue):
		return null
	for meme: Texture2D in preload("res://effets/ecran_mvp.gd").MEMES:
		var apercu := TextureRect.new()
		apercu.texture = meme
		vue.add_child(apercu)
	var brouillage := creer_indicateur_brouille()
	brouillage.custom_viewport = vue
	vue.add_child(brouillage)
	brouillage.show()
	return drone
