## Navigation commune à la grille de départ et aux menus du HUD.
extends RefCounted

const ACTIONS := [&"ui_up", &"ui_down", &"ui_left", &"ui_right", &"ui_focus_prev", &"ui_focus_next"]
var direction_stick := &""
var repetition := 0

## Les conteneurs donnent l'ordre avant même la première mise en page.
## Ailleurs, grouper les enfants par hauteur locale. Une liste défilante
## garde ainsi toutes ses lignes entre son en-tête et son pied de page.
func _lignes(parent: Control) -> Array:
	var lignes := []
	var enfants := parent.get_children()
	if parent is not Container:
		enfants = enfants.filter(func(n): return n is Control)
		enfants.sort_custom(_avant)
	var ligne := []
	var y := 0
	for enfant in enfants:
		if enfant is not Control or not enfant.is_visible_in_tree():
			continue
		if enfant is not BaseButton and enfant is not LineEdit and enfant is not Slider:
			if enfant.get_child_count() > 0:
				lignes.append_array(_lignes(enfant))
			continue
		if enfant.get_focus_mode_with_override() != Control.FOCUS_ALL or (enfant is BaseButton and enfant.disabled):
			continue
		if ligne.is_empty() or parent is VBoxContainer or (parent is not HBoxContainer and y != roundi(enfant.position.y)):
			ligne = []
			lignes.append(ligne)
			y = roundi(enfant.position.y)
		ligne.append(enfant)
	return lignes

## Pendant la glissade des cartes, leur abscisse cible reste stable.
func _avant(a: Control, b: Control) -> bool:
	if roundi(a.position.y) != roundi(b.position.y):
		return a.position.y < b.position.y
	return a.get_meta(&"x_menu", a.position.x) < b.get_meta(&"x_menu", b.position.x)

## Relever les lignes à chaque geste, après les changements de mode, d'onglet
## ou de salons. Aux extrémités, seule la tabulation boucle.
func traiter(menu: Control, ev: InputEvent) -> bool:
	if menu.has_meta("depart_rejoindre") and ev.is_pressed() and not ev.is_echo():
		var validation: bool = (ev is InputEventJoypadButton and ev.button_index == JOY_BUTTON_A) or (ev is InputEventKey and ev.keycode in [KEY_ENTER, KEY_KP_ENTER])
		var cible := menu.get_viewport().gui_get_focus_owner()
		if validation and cible and cible.has_meta("salon"):
			menu.get_meta("depart_rejoindre").call()
			return true
	if ev is InputEventJoypadButton and ev.pressed:
		var raccourci: String = {JOY_BUTTON_Y: "depart_y", JOY_BUTTON_X: "depart_x", JOY_BUTTON_START: "depart_start"}.get(ev.button_index, "")
		if not raccourci.is_empty() and menu.has_meta(raccourci):
			menu.get_meta(raccourci).call()
			return true
	var action := &""
	for nom in ACTIONS:
		if ev.is_action_pressed(nom, true, true):
			action = nom
			break
	if ev is InputEventJoypadMotion:
		if action == &"":
			if direction_stick != &"" and ev.is_action_released(direction_stick):
				direction_stick = &""
			return false
		var maintenant := Time.get_ticks_msec()
		if action == direction_stick and maintenant < repetition:
			return true
		repetition = maintenant + (130 if action == direction_stick else 350)
		direction_stick = action
	if action == &"":
		return false
	var focus := menu.get_viewport().gui_get_focus_owner()
	if focus and not menu.is_ancestor_of(focus):
		return false
	var horizontal := action in [&"ui_left", &"ui_right"]
	if horizontal and focus is LineEdit:
		return not focus.is_editing()
	if horizontal and focus is HSlider:
		return false # Déplacement du curseur natif.
	var lignes := _lignes(menu)
	var pas := -1 if action in [&"ui_left", &"ui_up", &"ui_focus_prev"] else 1
	for i in lignes.size():
		var ligne: Array = lignes[i]
		var j := ligne.find(focus)
		if j < 0:
			continue
		if horizontal:
			if ligne.size() == 2 and ligne[0] is Button and ligne[1] is Button and ligne[0].text == "‹" and ligne[1].text == "›":
				ligne[0 if pas < 0 else 1].pressed.emit()
			elif j + pas >= 0 and j + pas < ligne.size():
				ligne[j + pas].grab_focus()
		elif action in [&"ui_focus_next", &"ui_focus_prev"]:
			if j + pas >= 0 and j + pas < ligne.size():
				ligne[j + pas].grab_focus()
			else:
				lignes[posmod(i + pas, lignes.size())][0 if pas > 0 else -1].grab_focus()
		elif i + pas >= 0 and i + pas < lignes.size():
			var suivante: Array = lignes[i + pas]
			suivante[mini(j, suivante.size() - 1)].grab_focus()
		return true
	if not lignes.is_empty():
		lignes[0][0].grab_focus()
	return true
