class_name EcranChargement
extends CanvasLayer

## Destination, étape en cours et une seule barre de progression réelle.
## Sur le web, la page dessine la barre à l’emplacement de %Progression : son reflet est
## animé par le compositeur du navigateur et continue pendant une compilation WebGL
## synchrone, quand Godot ne peut plus redessiner. Godot place la barre et fixe sa valeur.

var web := OS.has_feature("web")
signal annulation_demandee
var confirmation: Control
var solo := false


func _ready() -> void:
	%Annuler.pressed.connect(_demander_annulation)
	var ui := preload("res://ui/refonte/depart/ecrans.gd")
	for etat in ["normal", "hover", "pressed"]:
		%Annuler.add_theme_stylebox_override(etat, ui.style(Color("173934cc"), 30, true))
	var focus := ui.style(Color.TRANSPARENT, 30, true)
	focus.border_color = ui.CITRON
	focus.set_border_width_all(3)
	%Annuler.add_theme_stylebox_override("focus", focus)
	if not web:
		var plein := %Progression.get_theme_stylebox("fill").duplicate() as StyleBoxFlat
		plein.bg_color = Color("e2ff67")
		plein.shadow_color = Color("dcff5138")
		plein.shadow_size = 6
		%Progression.add_theme_stylebox_override("fill", plein)
		%Progression.draw.connect(_damier)
		return
	# Garde la place de la barre Godot sans la dessiner : une seule barre à l’écran.
	%Progression.self_modulate.a = 0.0
	JavaScriptBridge.eval("""
		document.getElementById('ggk-chargement')?.remove();
		const barre = document.createElement('div');
		barre.id = 'ggk-chargement';
		barre.style.cssText = 'position:fixed;left:-999px;top:0;width:0;height:0;overflow:hidden;'
			+ 'border-radius:8px;background:#ffffff36;pointer-events:none;z-index:20;overflow:visible';
		const plein = document.createElement('div');
		plein.style.cssText = 'height:100%;border-radius:inherit;background:#e2ff67;transform:scaleX(0);transform-origin:left;box-shadow:0 0 7px #deff534d;'
			+ 'transition:transform .3s ease-out';
		const reflet = document.createElement('div');
		reflet.style.cssText = 'position:absolute;inset:0;width:30%;will-change:transform;'
			+ 'background:linear-gradient(90deg,transparent,rgba(255,255,255,.55),transparent)';
		const cache = document.createElement('div');
		cache.style.cssText = 'position:absolute;inset:0;overflow:hidden;border-radius:inherit';
		const damier = document.createElement('div');
		damier.style.cssText = 'position:absolute;inset:0;transform:translateX(-100%);transition:transform .3s ease-out';
		const drapeau = document.createElement('div');
		drapeau.style.cssText = 'position:absolute;right:0;height:100%;aspect-ratio:3;border-radius:4px;background:repeating-conic-gradient(#65963b 0 25%,transparent 0 50%) 0 0/22.222% 66.667%';
		damier.append(drapeau);
		cache.append(damier, reflet);
		barre.append(plein, cache);
		document.body.appendChild(barre);
		reflet.animate([{transform:'translateX(-100%)'},{transform:'translateX(340%)'}],
			{duration:1100,iterations:Infinity});
	""")
	get_viewport().size_changed.connect(_placer)
	%Progression.resized.connect(_placer)
	%Progression.item_rect_changed.connect(_placer)
	_placer.call_deferred()


func avancer(libelle: String, progression: float) -> void:
	%Etape.text = libelle
	%Progression.value = progression
	%Pourcentage.text = "%d %%" % roundi(clampf(progression, 0, 100))
	if web:
		JavaScriptBridge.eval("(function(b){if(b){const t=%f;b.firstChild.style.transform='scaleX('+t+')';b.lastChild.firstChild.style.transform='translateX('+((t-1)*100)+'%%)'}})(document.getElementById('ggk-chargement'))"
			% clampf(progression / %Progression.max_value, 0.0, 1.0))


func _damier() -> void:
	var barre: ProgressBar = %Progression
	var cote := barre.size.y / 3.0
	var fin := barre.size.x * barre.ratio
	var carre := preload("res://ui/refonte/en_jeu/style.gd").boite(Color("65963b"), 1)
	for x in 9:
		var gauche := fin - (x + 1) * cote
		if gauche < 0:
			break
		for y in 3:
			if (x + y) % 2 == 0:
				barre.draw_style_box(carre, Rect2(gauche, y * cote, cote, cote))

## Le catalogue et le salon courant déterminent le lieu. Aucun texte de démonstration.
func configurer(salon: Dictionary, annulable := false, hors_ligne := false) -> void:
	solo = hors_ligne
	%Annuler.visible = annulable
	var id := str(salon.get("piste_id", salon.get("arene_id", "")))
	if id.is_empty():
		id = str(salon.get("arene_id", ""))
	var pistes := preload("res://ui/grille_depart.gd").PISTES
	var arenes := preload("res://arenes/catalogue.gd")
	if id.is_empty():
		for cle in pistes.keys() + arenes.ARENES.keys():
			if salon.get("arene", "") == pistes.get(cle, arenes.nom(cle)):
				id = cle
				break
	if id in pistes or id in arenes.ARENES:
		%Carte.texture = load("res://ui/vitrine/arenes/%s.webp" % id)
		%CarteNom.text = pistes.get(id, arenes.nom(id))
	else:
		%Carte.texture = preload("res://ui/refonte/depart/fond-base.webp")
		%CarteNom.text = str(salon.get("nom", ""))
	%Mode.text = "Speedrun" if salon.get("speedrun", false) else str(salon.get("mode", ""))
	if salon.has("cylindree"):
		%Mode.text += " · %d cc" % int(salon.cylindree)


func _demander_annulation() -> void:
	if is_instance_valid(confirmation):
		return
	confirmation = preload("res://ui/refonte/depart/dialogue_connexion.gd").new()
	confirmation.tactile = preload("res://ui/hud/commandes_tactiles.gd").disponible() or get_viewport().get_visible_rect().size.aspect() > 1.95
	%Annuler.focus_mode = Control.FOCUS_NONE
	add_child(confirmation)
	confirmation.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if solo:
		confirmation.configurer("Annuler le chargement ?", "Vous reviendrez au menu.", false, "Continuer", "Retour au menu")
	else:
		confirmation.configurer("Annuler la connexion ?", "Vous reviendrez à la liste des serveurs.", false, "Continuer", "Retour à la liste")
	confirmation.annule.connect(func(): annulation_demandee.emit())
	confirmation.accepte.connect(func(_valeur):
		confirmation.queue_free()
		confirmation = null
		%Annuler.focus_mode = Control.FOCUS_ALL
		%Annuler.grab_focus())
	if web:
		_voiler_barre(true)
		confirmation.accepte.connect(func(_valeur): _voiler_barre(false))


func _voiler_barre(actif: bool) -> void:
	# La barre HTML est superposée au canevas, hors du flou appliqué par Godot.
	JavaScriptBridge.eval("""(function(b){
		if (b) { b.style.opacity = '%s'; b.style.filter = '%s'; }
	})(document.getElementById('ggk-chargement'))""" % [
		"0.35" if actif else "1", "blur(4px)" if actif else "none"])


func _unhandled_input(event: InputEvent) -> void:
	if not %Annuler.visible or is_instance_valid(confirmation):
		return
	if event.is_pressed() and ((event is InputEventKey and event.keycode == KEY_ESCAPE) or (event is InputEventJoypadButton and event.button_index == JOY_BUTTON_B)):
		_demander_annulation()
		get_viewport().set_input_as_handled()


## Recopie le rectangle de %Progression (coordonnées de la fenêtre) en pixels CSS.
func _placer() -> void:
	var barre: ProgressBar = %Progression
	var transformation := barre.get_viewport().get_screen_transform() * barre.get_global_transform_with_canvas()
	var coin := transformation * Vector2.ZERO
	var taille := transformation.get_scale() * barre.size
	JavaScriptBridge.eval("""(function(b){if(!b)return;const r=window.devicePixelRatio||1;
		b.style.left=(%f/r)+'px';b.style.top=(%f/r)+'px';b.style.width=(%f/r)+'px';b.style.height=(%f/r)+'px';
		b.style.borderRadius=(%f/r)+'px'})(document.getElementById('ggk-chargement'))""" % [
		coin.x, coin.y, taille.x, taille.y, 5.0 * transformation.get_scale().y])


func _exit_tree() -> void:
	if web:
		JavaScriptBridge.eval("document.getElementById('ggk-chargement')?.remove()")
