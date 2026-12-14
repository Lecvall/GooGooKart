## Le serveur valide les cibles, les trois munitions, la cadence et les dégâts.
## La caméra et son réticule restent exclusivement chez le pilote qui vise.
extends Node

const MISSILES := 3
const CADENCE := 0.5
const RAYON := 4.0
const DEGATS := 40
const HAUTEUR := 26.0
var camera: Camera3D
var precedente: Camera3D
var ecran: Control
var couche: CanvasLayer
var numero_local := 0
var curseur := Vector2.ZERO
var mode_souris := Input.MOUSE_MODE_VISIBLE
var demande := false
var delai_local := 0.0
var peripherique := "souris"
var axes_manettes := {}
var point_demande := Vector2.ZERO
var sol_vise := {}
var contour := PackedVector2Array()
@onready var pouvoirs := get_parent()

static func degats(distance: float) -> int:
	return roundi(DEGATS * clampf(1.0 - maxf(0, distance) / RAYON, 0, 1))

func limites(id := 0) -> Rect2:
	var arene := pouvoirs.get_parent().get_node_or_null("Arene")
	contour = arene.get_meta("audit_contour", PackedVector2Array()) if arene else PackedVector2Array()
	if not contour.is_empty():
		var rect := Rect2(contour[0], Vector2.ZERO)
		for point in contour:
			rect = rect.expand(point)
		return rect
	# Les toits n'ont pas de contour d'audit : leurs départs couvrent l'arène.
	var points: Array[Node] = get_tree().get_nodes_in_group("points_reapparition")
	if arene and not points.is_empty():
		var premier: Vector3 = points[0].global_position
		var rect := Rect2(Vector2(premier.x, premier.z), Vector2.ZERO)
		for point: Node3D in points:
			rect = rect.expand(Vector2(point.global_position.x, point.global_position.z))
		return rect.grow(12)
	# En course, cadrer le secteur de ce lanceur, indépendamment des autres frappes.
	var k: Kart = pouvoirs.kart(id)
	var centre := k.position if k else Vector3.ZERO
	return Rect2(Vector2(centre.x, centre.z) - Vector2(50, 40), Vector2(100, 80))

func ouvrir(n: int) -> void:
	var e: Dictionary = pouvoirs.effets[n]
	if e.cible != multiplayer.get_unique_id():
		return
	numero_local = n
	demande = false
	delai_local = 0
	axes_manettes.clear()
	for appareil in Input.get_connected_joypads():
		var axes := {}
		for axe in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y, JOY_AXIS_TRIGGER_RIGHT]:
			axes[axe] = Input.get_joy_axis(appareil, axe)
		axes_manettes[appareil] = axes
	peripherique = "tactile" if preload("res://ui/hud/commandes_tactiles.gd").disponible() else ("manette" if not Input.get_connected_joypads().is_empty() else "souris")
	if DisplayServer.get_name() == "headless":
		return
	precedente = get_viewport().get_camera_3d()
	mode_souris = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var rect := limites(e.source)
	camera = Camera3D.new()
	add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	var taille := get_viewport().get_visible_rect().size
	camera.size = maxf(rect.size.y, rect.size.x * taille.y / taille.x) * 1.12
	camera.position = Vector3(rect.get_center().x, 95, rect.get_center().y)
	camera.rotation_degrees = Vector3(-90, 0, 0)
	camera.far = 250
	camera.make_current()
	curseur = get_viewport().get_mouse_position() if peripherique == "souris" else taille * .5
	couche = CanvasLayer.new()
	# Le bouton tactile et le menu du HUD doivent rester au-dessus de la visée.
	couche.layer = 1
	add_child(couche)
	ecran = preload("res://ui/hud/visee_aerienne.gd").new()
	ecran.frappe = self
	couche.add_child(ecran)
	ecran.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func fermer(id: int) -> void:
	if id != multiplayer.get_unique_id():
		return
	numero_local = 0
	demande = false
	sol_vise.clear()
	axes_manettes.clear()
	Input.action_release("p1_objet")
	if is_instance_valid(camera):
		if is_instance_valid(precedente):
			precedente.make_current()
		camera.queue_free()
		camera = null
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = mode_souris
	if is_instance_valid(couche):
		couche.queue_free()
		ecran = null

func _exit_tree() -> void:
	if numero_local:
		fermer(multiplayer.get_unique_id())

func suspendre_visee(ouvert: bool) -> void:
	# Aucun clic du menu, ni tir en attente, ne doit devenir un missile à la reprise.
	demande = false
	if ouvert:
		axes_manettes.clear()
	if is_instance_valid(couche):
		couche.visible = not ouvert

func menu_ouvert() -> bool:
	return pouvoirs.get_parent().commandes_locales_suspendues

func _unhandled_input(evenement: InputEvent) -> void:
	if not numero_local or get_tree().paused:
		return
	# Le HUD, les boutons et la pause tactile traitent leurs entrées en premier.
	if menu_ouvert():
		return
	var nouveau_tir := false
	if evenement is InputEventMouse and evenement.device == InputEvent.DEVICE_ID_EMULATION:
		return # Un tap ne doit pas devenir un second clic ni changer l'aide affichée.
	if evenement is InputEventMouseMotion:
		peripherique = "souris"
		curseur = evenement.position
	elif evenement is InputEventMouseButton and evenement.button_index == MOUSE_BUTTON_LEFT and evenement.pressed:
		peripherique = "souris"
		curseur = evenement.position
		nouveau_tir = true
	elif evenement is InputEventScreenTouch and evenement.pressed and not evenement.canceled:
		peripherique = "tactile"
		curseur = evenement.position
		nouveau_tir = true
	elif evenement is InputEventJoypadMotion:
		var axes: Dictionary = axes_manettes.get_or_add(evenement.device, {})
		var ancien: float = axes.get(evenement.axis, 0.0)
		axes[evenement.axis] = evenement.axis_value
		if absf(evenement.axis_value) > .2:
			peripherique = "manette"
		if evenement.axis == JOY_AXIS_TRIGGER_RIGHT and evenement.axis_value > .3 and ancien <= .3:
			nouveau_tir = true
		elif evenement.is_action_pressed("p1_objet") and absf(ancien) <= .3 and absf(evenement.axis_value) > .3:
			nouveau_tir = true
	elif evenement.is_action_pressed("p1_objet") and not evenement.is_echo():
		peripherique = "manette" if evenement is InputEventJoypadButton else "souris"
		nouveau_tir = true
	else:
		return
	if nouveau_tir:
		demande = true
		# Mémoriser le point du clic/tap : un mouvement avant le tick ne déplace pas ce tir.
		point_demande = curseur
	get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if not is_instance_valid(camera) or get_tree().paused or menu_ouvert():
		return
	var taille := get_viewport().get_visible_rect().size
	for appareil in axes_manettes if peripherique == "manette" else {}:
		var axes: Dictionary = axes_manettes[appareil]
		var stick := Vector2(axes.get(JOY_AXIS_RIGHT_X, 0.0), axes.get(JOY_AXIS_RIGHT_Y, 0.0))
		if stick.length() < .2:
			stick = Vector2(axes.get(JOY_AXIS_LEFT_X, 0.0), axes.get(JOY_AXIS_LEFT_Y, 0.0))
		if stick.length() >= .2:
			peripherique = "manette"
			curseur += stick.limit_length() * taille.y * .7 * delta
	if peripherique == "manette":
		curseur = curseur.clamp(Vector2(20, 75), taille - Vector2(20, 60))
	delai_local = maxf(0, delai_local - delta)
	ecran.queue_redraw()

func _physics_process(_delta: float) -> void:
	if not is_instance_valid(camera):
		return
	if get_tree().paused or menu_ouvert():
		demande = false
		return
	sol_vise = cible_au_sol(curseur)
	if not demande:
		return
	demande = false
	if delai_local > 0:
		return
	var sol := cible_au_sol(point_demande)
	if not sol.is_empty():
		demander(sol.position)
		delai_local = CADENCE

func cible_au_sol(point: Vector2) -> Dictionary:
	var taille := get_viewport().get_visible_rect().size
	if point.y < 66 or point.y > taille.y - 46:
		return {}
	var origine := camera.project_ray_origin(point)
	var direction := camera.project_ray_normal(point)
	var sol: Dictionary = pouvoirs.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(origine, origine + direction * 250, 1))
	if sol.is_empty() or sol.normal.y < .45:
		return {}
	var rect := limites(multiplayer.get_unique_id())
	var position_sol := Vector2(sol.position.x, sol.position.z)
	if not rect.has_point(position_sol) or (not contour.is_empty() and not Geometry2D.is_point_in_polygon(position_sol, contour)):
		return {}
	return sol

func aide() -> String:
	var commandes := get_node("/root/Commandes")
	var touches: Array[String] = []
	for ev in InputMap.action_get_events("p1_objet"):
		if peripherique == "souris" and ev is InputEventKey:
			touches.append(commandes._nom_touche(ev))
		elif peripherique == "manette" and ev is InputEventJoypadButton:
			touches.append(commandes.NOMS_BOUTONS.get(ev.button_index, "Bouton %d" % ev.button_index))
	match peripherique:
		"tactile": return "Touche le sol pour viser et tirer · 3 missiles"
		"manette": return "Vise avec les sticks · R2" + (" / " + " / ".join(touches) if not touches.is_empty() else "") + " pour tirer · 3 missiles"
	return "Vise avec la souris · Clic gauche" + (" / " + " / ".join(touches) if not touches.is_empty() else "") + " pour tirer · 3 missiles"

func demander(cible: Vector3) -> void:
	if multiplayer.is_server():
		tirer_pour(multiplayer.get_unique_id(), cible)
	else:
		tirer.rpc_id(1, cible)

@rpc("any_peer", "reliable")
func tirer(cible: Vector3) -> void:
	tirer_pour(multiplayer.get_remote_sender_id(), cible)

func tirer_pour(id: int, cible: Vector3) -> void:
	if not multiplayer.is_server() or pouvoirs.get_parent().phase != "en_cours" or not cible.is_finite():
		return
	if pouvoirs.combat.etats.get(id, {}).get("pv", 0) <= 0:
		return
	var n := 0
	for cle: int in pouvoirs.effets:
		if pouvoirs.effets[cle].type == "frappe" and pouvoirs.effets[cle].cible == id:
			n = cle
			break
	if not n:
		return
	var e: Dictionary = pouvoirs.effets[n]
	var quantite: int = e.pose_sol.get("missiles", MISSILES)
	if quantite <= 0 or e.age + .00001 < e.get("prochain_tir", 0.0) or e.restant <= 0:
		return
	var rect := limites(id)
	var point := Vector2(cible.x, cible.z)
	if not rect.has_point(point) or (not contour.is_empty() and not Geometry2D.is_point_in_polygon(point, contour)):
		return
	# Le client fournit un point, jamais l'altitude réelle ni les dégâts.
	var rayon := PhysicsRayQueryParameters3D.create(Vector3(cible.x, 100, cible.z), Vector3(cible.x, -40, cible.z), 1)
	var sol: Dictionary = pouvoirs.get_world_3d().direct_space_state.intersect_ray(rayon)
	if sol.is_empty() or sol.normal.y < .45:
		return
	e.prochain_tir = e.age + CADENCE
	munitions.rpc(n, quantite - 1)
	var depart: Vector3 = sol.position + Vector3.UP * HAUTEUR
	if pouvoirs.get_parent().journal:
		print("Cible de frappe ", sol.position)
	pouvoirs.ajouter("bouteille", id, 0, depart, Vector3.DOWN * HAUTEUR)
	if quantite == 1:
		pouvoirs.retirer.rpc(n)

@rpc("authority", "call_local", "reliable")
func munitions(n: int, quantite: int) -> void:
	if pouvoirs.effets.has(n):
		pouvoirs.effets[n].pose_sol["missiles"] = quantite

func simuler(_n: int, e: Dictionary) -> void:
	var k: Kart = pouvoirs.kart(e.cible)
	if k:
		k.position = e.position
		k.velocity = Vector3.ZERO
	if e.cible < 0 and e.age >= e.get("prochain_tir", .45):
		var autres: Array[int] = pouvoirs.adversaires(e.source)
		if not autres.is_empty():
			tirer_pour(e.source, pouvoirs.position_cible(autres.pick_random()))

## Les trois destinations sont figées au même instant, sans ouvrir de caméra.
func salve_course(id: int, k: Kart) -> bool:
	var ultis: RefCounted = pouvoirs.get_parent().course.ultis
	var touches := {}
	var premiere := true
	for distance in preload("res://modes/course/cylindree.gd").impacts(ultis.course.facteur):
		var repere: Transform3D = ultis.repere_devant(k, distance)
		var sol := preload("res://partie/pose_sol.gd").sonder(pouvoirs.get_world_3d().direct_space_state,
			repere.origin, 2, 2, repere.basis.y)
		if sol.is_empty():
			continue
		var surface: Dictionary = ultis.surface_kart(k)
		ultis.avancer(surface, sol.position, distance + 2.0)
		if surface.pont and ultis.course.variante.pont_fondu:
			continue
		surface.normale = sol.normal
		surface.rayon = 3.0
		surface.premiere = premiere
		var chute: Vector3 = -sol.normal * HAUTEUR
		pouvoirs.ajouter("bouteille", id, 0, sol.position - chute, chute, -1, surface)
		pouvoirs.effets[pouvoirs.numero].touches = touches
		premiere = false
	return not premiere

func exploser(n: int, e: Dictionary) -> void:
	var centre: Vector3 = e.position + e.direction
	pouvoirs.retirer.rpc(n)
	if e.ulti_course:
		var ultis: RefCounted = pouvoirs.get_parent().course.ultis
		impact.rpc(centre, e.pose_sol.normale, e.pose_sol.rayon)
		for autre in pouvoirs.adversaires(e.source):
			var pos: Vector3 = pouvoirs.position_cible(autre)
			if e.touches.has(autre) or centre.distance_to(pos) > e.pose_sol.rayon:
				continue
			if not ultis.meme_branche(e.pose_sol, autre, centre) or not ultis.libre(centre + e.pose_sol.normale * .45, pos + pouvoirs.kart(autre).haut_effets() * .45):
				continue
			e.touches[autre] = true
			if pouvoirs.vulnerable(autre):
				ultis.impact(e, autre)
		return
	impact.rpc(centre, Vector3.UP, RAYON)
	for autre in pouvoirs.adversaires(e.source):
		var position_cible: Vector3 = pouvoirs.position_cible(autre)
		var ecart := position_cible - centre
		# Une autre hauteur d'étage ne reçoit pas l'explosion du toit.
		if absf(ecart.y) > 2.5:
			continue
		var distance := Vector2(ecart.x, ecart.z).length()
		var blessure := degats(distance)
		if blessure <= 0:
			continue
		var mur := PhysicsRayQueryParameters3D.create(centre + Vector3.UP * .45, position_cible + Vector3.UP * .45, 1)
		if not pouvoirs.get_world_3d().direct_space_state.intersect_ray(mur).is_empty():
			continue
		if pouvoirs.vulnerable(autre):
			pouvoirs.combat.blesser(autre, e.source, blessure, "éclaboussé")

@rpc("authority", "call_local", "reliable")
func impact(centre: Vector3, normale := Vector3.UP, rayon := RAYON) -> void:
	pouvoirs.formes.lancer(pouvoirs, "bulles", centre, {"temporaire":true, "duree":.8, "rayon":rayon, "orientation":preload("res://partie/pose_sol.gd").orientation(normale)})
	pouvoirs.combat.explosion.emit(centre)
	if pouvoirs.get_parent().journal:
		print("Explosion de bulles d'eau")
