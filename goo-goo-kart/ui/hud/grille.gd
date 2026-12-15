extends Control

const BASE := Color("#173934")
const VERT := Color("#007a68")
const CITRON := Color("#d6ff4b")
const PALE := Color("#c8e7dd")
const BORD := Color("#639584")
const ROUGE := Color("#ff5969")
const TITRE := preload("res://ui/polices/gras_italique.tres")
const POUVOIRS := preload("res://partie/pouvoirs.gd")
const OBJETS := {"Knacki froide":"knacki", "Eau gazeuse à prouts":"eau", "Salve de pop-ups":"popups", "Bouclier":"bouclier", "Mine glitch":"mine",
	"Confiture de fraises":"fraises", "Confiture de pommes":"pommes",
	"Crâne FAAAH":"crane", "Sauce Lawin":"lawin", "Caca boudin":"caca", "Drone de combat":"drone"}
const RUBRIQUES := {
	"classement":["course","lignes"], "objet":["arme","charges","verrou"], "fil_eliminations":["fil"],
	"pouvoir":["pilote","pouvoir","pct","sec"], "alerte":["alerte"],
	"compteurs":["course","rang","total","pv","pulse"],
	"horloge":["course","cylindree","tour","temps","record","tour_ecoule","speedrun","ecart_record"]
}
var rubrique := ""
var panneaux := {}
var preparation := false
var tactile := false
const GRAS := preload("res://ui/polices/gras.tres")
static var images := {}
static var styles := {}
var donnees := {}
var largeur: float
var hauteur: float
var animation_alerte: Tween
var avance_alerte := 1.0

func _ready() -> void:
	if not images.is_empty(): return
	for nom in ["knacki","eau","popups","bouclier","mine","fraises","pommes","crane","lawin","caca","drone","grille","medaille","googoo","hmigo","remy","carbo","aleatoire","dj_alpinus","margeniol","vinaigre"]:
		images[nom] = load("res://ui/hud/%s.webp" % nom)

# La vue de préparation dessine chaque texture avant la connexion WebSocket.
func prechauffer() -> void:
	preparation = true
	custom_minimum_size = Vector2(64,64)
	queue_redraw()

func afficher(etat: Dictionary) -> void:
	if panneaux.is_empty():
		for nom: String in RUBRIQUES:
			var panneau: Control = get_script().new()
			panneau.rubrique = nom
			panneau.tactile = tactile
			panneau.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(panneau)
			panneau.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			panneaux[nom] = panneau
	for nom: String in RUBRIQUES:
		var panneau: Control = panneaux[nom]
		for champ: String in RUBRIQUES[nom]:
			if panneau.donnees.get(champ) != etat.get(champ):
				panneau.donnees = etat
				if nom == "alerte":
					panneau.animer_alerte()
				panneau.queue_redraw()
				break
	for nom: String in ["objet","pouvoir"]:
		panneaux[nom].visible = not etat.get("speedrun",false) and (nom != "objet" or etat.get("objets", true))
	# Le tableau des scores recouvre ces rubriques, qui répètent les mêmes noms.
	for nom: String in ["classement","fil_eliminations","alerte"]:
		panneaux[nom].visible = not etat.get("tableau",false)

func animer_alerte() -> void:
	if animation_alerte:
		animation_alerte.kill()
	avance_alerte = 1.0
	if not str(donnees.alerte).begins_with("ORDRE"):
		return
	avance_alerte = 0.0
	animation_alerte = create_tween()
	animation_alerte.tween_method(func(valeur: float):
		avance_alerte = valeur
		queue_redraw(), 0.0, 1.0, .30)

func style(couleur: Color, rayon: int, bord: Color, ombre: int) -> StyleBoxFlat:
	var cle := [couleur, rayon, bord, ombre]
	if not styles.has(cle):
		var boite := StyleBoxFlat.new()
		boite.bg_color = couleur
		boite.set_corner_radius_all(rayon)
		boite.corner_detail = 10
		boite.set_border_width_all(1 if bord.a else 0)
		boite.border_color = bord
		boite.shadow_size = ombre
		boite.shadow_color = Color("#04202950")
		boite.shadow_offset = Vector2(0,4)
		styles[cle] = boite
	return styles[cle]

func boite(x: float,y: float,w: float,h: float,c := BASE,r := 21,b := BORD,o := 7) -> void:
	draw_style_box(style(c,r,b,o),Rect2(x,y,w,h))

func carte(x: float, y: float, w: float, h: float, bord := BORD) -> void:
	boite(x,y,w,h,VERT,21,bord)
	boite(x+1,y+1,w-2,h-5,BASE,20,Color.TRANSPARENT,0)

func texte(s: String,x: float,y: float,taille: int,c := Color.WHITE,italique := false,w := -1.0,align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var police: Font = TITRE if italique else GRAS
	while w > 0 and taille > 13 and police.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,taille).x > w:
		taille -= 1
	draw_string(police,Vector2(x,y),s,align,w,taille,c)

func image(nom: String,x: float,y: float,d: float) -> void:
	if images.has(nom):
		var texture: Texture2D = images[nom]
		var dim := texture.get_size()
		dim *= d / maxf(dim.x,dim.y)
		draw_texture_rect(texture,Rect2(Vector2(x,y)+(Vector2.ONE*d-dim)/2,dim),false)

func eclat(centre: Vector2, rayon: float, couleur: Color) -> void:
	var points := PackedVector2Array()
	for i in 8:
		points.append(centre + Vector2.UP.rotated(i*TAU/8) * (rayon if i%2 == 0 else rayon*.3))
	draw_colored_polygon(points,couleur)

func damier(x: float,y: float) -> void:
	for i in 4:
		for j in 4:
			if (i+j)%2 == 0:
				draw_rect(Rect2(x+i*7-j,y+j*7,7,7),CITRON)

func _draw() -> void:
	if preparation:
		for texture: Texture2D in images.values():
			draw_texture_rect(texture,Rect2(0,0,8,8),false)
		boite(0,0,8,8)
		# Même police et mêmes tailles que les premières cartes après la connexion.
		for taille in [17,18,19,20,21,22,23]:
			texte("Classement MOI ÉCART Prêt 0123456789… /",0,35,taille)
		for taille in [24,27,31,35,55,59]:
			texte("Classement 0123456789:./ᵉʳ",0,35,taille,Color.WHITE,true)
		boite(0,0,8,8,Color("#352321"),20,Color("#ffc278"))
		texte("ORDRE DE RÉMY",0,20,18)
		for ordre: String in POUVOIRS.ORDRES:
			texte(ordre,0,56,31,Color.WHITE,true)
		return
	if rubrique.is_empty() or donnees.is_empty(): return
	var facteur := minf(size.x/1920,size.y/1080)
	if tactile:
		facteur = minf(size.x/1660, size.y/900)
	if facteur <= 0: return
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE*facteur)
	largeur = size.x/facteur
	hauteur = size.y/facteur
	call(rubrique)

func alerte() -> void:
	var message: String = donnees.alerte
	if not message.is_empty():
		var remy := message.begins_with("ORDRE")
		# Une seconde ligne, plus petite, précise l'alerte (ex. : joueurs prêts).
		var sous := message.get_slice("\n",1) if not remy and "\n" in message else ""
		var libelle := message.get_slice(" · ",1) if remy else message.get_slice("\n",0)
		var w := 280 if message.length()>6 else 176
		if remy:
			w = maxi(w, ceili(TITRE.get_string_size(libelle,HORIZONTAL_ALIGNMENT_LEFT,-1,31).x) + 88)
		if sous:
			w = 480
		var h := 76 if remy else (92 if sous else 56)
		var x := (largeur-w)/2
		var y := hauteur*.36-h/2.0
		if remy and avance_alerte < 1:
			var facteur := size.x / largeur
			var centre := Vector2(x+w/2.0, y+h/2.0)
			var echelle := lerpf(.76, 1.0, ease(avance_alerte, .34))
			var secousse := Vector2(sin(avance_alerte*34), cos(avance_alerte*27)) * (1-avance_alerte) * 9
			draw_set_transform((centre*(1-echelle)+secousse)*facteur, 0, Vector2.ONE*echelle*facteur)
		boite(x,y,w,h,Color("#352321"),20,Color("#ffc278"))
		if remy:
			image("remy",x+22,y+15,46)
			texte("ORDRE DE RÉMY",x+72,y+25,18,Color("#ffdcbd"),false,w-88,HORIZONTAL_ALIGNMENT_CENTER)
		texte(libelle,x+(72 if remy else 8),y+(41 if sous else h-15),31,Color("#ffe0ac"),true,w-(88 if remy else 16),HORIZONTAL_ALIGNMENT_CENTER)
		if sous:
			texte(sous,x+12,y+h-17,20,Color("#ffdcbd"),false,w-24,HORIZONTAL_ALIGNMENT_CENTER)

func classement() -> void:
	var lignes: Array = donnees.lignes
	boite(40,36,354,70+44*lignes.size())
	boite(48,44,338,48,VERT,13,Color.TRANSPARENT,0)
	damier(63,55)
	texte("Classement",96,78,27,Color.WHITE,true)
	texte("ÉCART" if donnees.course else "ÉLIM.",255,76,18,PALE,true)
	draw_colored_polygon(PackedVector2Array([Vector2(342,45),Vector2(360,45),Vector2(339,91),Vector2(321,91)]),CITRON)
	for i in lignes.size():
		var e: Dictionary = lignes[i]
		var y := 98+44*i
		var couleur: Color = BASE if e.moi else e.get("couleur", Color.WHITE)
		if e.moi or i%2:
			boite(48,y,338,44,CITRON if e.moi else Color("#20413b"),8,Color.TRANSPARENT,0)
		if i == 0: image("medaille",49,y+2,40)
		texte(str(i+1),50,y+30,20,Color.WHITE if i == 0 else couleur,false,38,HORIZONTAL_ALIGNMENT_CENTER)
		image(e.pilote,96,y+6,32)
		var largeur_score := GRAS.get_string_size(e.score,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x
		var disponible := 230.0-largeur_score
		if e.moi: disponible -= 47
		var nom := TextLine.new()
		nom.add_string(e.nom,GRAS,21)
		nom.width = disponible
		nom.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		nom.draw(get_canvas_item(),Vector2(136,y+30-nom.get_line_ascent()),couleur)
		if e.moi:
			var avance := minf(disponible,GRAS.get_string_size(e.nom,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x)
			texte("MOI",143+avance,y+28,17,BASE)
		texte(e.score,377-largeur_score,y+29,19,couleur)

func objet() -> void:
	var nom: String = donnees.arme
	var libelle := "Emplacement vide" if nom.is_empty() else nom
	if nom == "Triple turbo":
		libelle += " × %d" % donnees.charges
	var w := maxf(290,TITRE.get_string_size(libelle,HORIZONTAL_ALIGNMENT_LEFT,-1,24).x+118)
	var x := largeur-40-w
	carte(x,36,w,98)
	texte("OBJET EN MAIN",x+12,75,19,PALE,false,w-112,HORIZONTAL_ALIGNMENT_RIGHT)
	texte(libelle,x+12,106,24,Color.WHITE,true,w-112,HORIZONTAL_ALIGNMENT_RIGHT)
	boite(largeur-126,45,77,77,BASE if nom.is_empty() else VERT,13,BORD,0)
	if nom.is_empty(): texte("—",largeur-126,91,24,PALE,false,77,HORIZONTAL_ALIGNMENT_CENTER)
	elif nom == "Aspiration":
		var centre := Vector2(largeur-88,80)
		draw_arc(centre,18,0,PI,24,ROUGE,13,true)
		for cote in [-1,1]:
			var point := centre + Vector2(cote*18,0)
			draw_line(point,point+Vector2.UP*17,ROUGE,13,true)
			draw_line(point+Vector2.UP*17,point+Vector2.UP*25,Color.WHITE,13,true)
	elif nom in ["Turbo","Triple turbo"]:
		for i in 3:
			var p := Vector2(largeur-108+i*16,84)
			var couleur := CITRON if nom == "Turbo" or i < donnees.charges else BORD
			draw_polyline([p+Vector2(-4,-17),p+Vector2(7,0),p+Vector2(-4,17)],couleur,7,true)
	else: image(OBJETS.get(nom,""),largeur-122,49,69)
	if donnees.get("verrou",""):
		boite(largeur-330,144,290,43,CITRON,14)
		texte(donnees.verrou,largeur-330,173,21,BASE,true,290,HORIZONTAL_ALIGNMENT_CENTER)

func pouvoir() -> void:
	var x := largeur-111
	var y := 222.0 if tactile else hauteur-105
	var nom: String = donnees.pouvoir
	var w := maxf(220,TITRE.get_string_size(nom,HORIZONTAL_ALIGNMENT_LEFT,-1,24).x+51)
	carte(x-56-w,y-57,w,114)
	texte("GOOGOO TIME",x-44-w,y-27,19,PALE,false,w-41,HORIZONTAL_ALIGNMENT_RIGHT)
	texte(nom,x-44-w,y+4,24,Color.WHITE,true,w-41,HORIZONTAL_ALIGNMENT_RIGHT)
	var pct: int = donnees.pct
	var pret := pct == 100
	var statut := ("Prêt" if tactile else "Prêt · F / Y") if pret else ("%d %% · %d s" % [pct,donnees.sec] if pct>=0 else "—")
	if pret:
		var largeur_pastille := GRAS.get_string_size(statut,HORIZONTAL_ALIGNMENT_LEFT,-1,23).x+41
		var gauche := x-87-largeur_pastille
		boite(gauche,y+10,largeur_pastille,34,CITRON,17,Color.TRANSPARENT,0)
		eclat(Vector2(gauche+14,y+27),9,BASE)
		for i in range(12,0,-1):
			draw_circle(Vector2(x,y),70+i,Color(CITRON,.035),true,-1,true)
	if pret:
		texte(statut,x-51-w,y+35,23,BASE,false,w-47,HORIZONTAL_ALIGNMENT_RIGHT)
	else:
		texte(statut,x-44-w,y+38,23,CITRON,false,w-41,HORIZONTAL_ALIGNMENT_RIGHT)
	draw_circle(Vector2(x,y),71,Color("#151a20"),true,-1,true)
	image(donnees.pilote,x-45,y-45,90)
	image("grille",x-65,y-65,130)
	draw_arc(Vector2(x,y),67,-PI/2,1.5*PI,96,Color("#27373e"),7,true)
	if pct>0: draw_arc(Vector2(x,y),67,-PI/2,-PI/2+TAU*pct/100,96,CITRON,7,true)
	if pret: eclat(Vector2(x+56,y-59),17,Color("#fff9ce"))

func compteurs() -> void:
	var course: bool = donnees.course
	var y := hauteur - 38.0
	if tactile:
		var taille_commandes := minf(size.x/760, size.y/390)
		y = hauteur - 134 * taille_commandes * largeur/size.x
	if course:
		carte(40,y-106,170,106)
		texte("PLACEMENT",57,y-77,19,PALE)
		texte(donnees.rang,57,y-24,55,CITRON,true,82)
		var fin_rang := 57+TITRE.get_string_size(donnees.rang,HORIZONTAL_ALIGNMENT_LEFT,-1,55).x
		if donnees.total > 0: texte("/ %d" % donnees.total,fin_rang+5,y-23,22,PALE)
	else:
		var pv: int = donnees.pv
		var couleur := CITRON if pv>=25 else ROUGE.lerp(Color("#bb4757"),donnees.pulse/8.0)
		if pv < 25:
			var halo := style(Color.TRANSPARENT,21,couleur,12)
			halo.set_border_width_all(3)
			halo.shadow_color = Color(ROUGE, .65-.05*donnees.pulse)
			halo.shadow_offset = Vector2.ZERO
			draw_style_box(halo,Rect2(37,y-135,270,138))
		carte(40,y-132,264,132,BORD if pv>=25 else couleur)
		texte("VIE CRITIQUE" if pv<25 else "VIE",57,y-101,19,PALE if pv>=25 else Color("#ffa5af"))
		texte(str(pv),57,y-47,59,couleur,true)
		texte("/ 100 PV",63+TITRE.get_string_size(str(pv),HORIZONTAL_ALIGNMENT_LEFT,-1,59).x,y-47,22,PALE)
		boite(57,y-30,229,13,Color("#405953"),7,Color.TRANSPARENT,0)
		if pv>0: boite(57,y-30,229*pv/100.0,13,couleur,7,Color.TRANSPARENT,0)

func horloge() -> void:
	if donnees.course:
		var x := largeur/2-288
		boite(x,36,576,79)
		damier(x+19,62)
		if donnees.has("ecart_record") and donnees.tour_ecoule.is_empty():
			boite(x+116,123,344,48)
			texte(donnees.ecart_record,x+128,154,22,CITRON,false,320,HORIZONTAL_ALIGNMENT_CENTER)
		elif not donnees.tour_ecoule.is_empty():
			boite(x+116,123,344,48)
			texte("TOUR EN COURS   "+donnees.tour_ecoule,x+128,154,22,PALE,false,320,HORIZONTAL_ALIGNMENT_CENTER)
		var dx := 53
		for champ in [["TOUR",donnees.tour,128],[("SPEEDRUN · %dcc" if donnees.get("speedrun",false) else "COURSE · %dcc") % donnees.cylindree,donnees.temps,185],["MEILLEUR TOUR",donnees.record,200]]:
			texte(champ[0],x+dx+8,63,19,PALE,false,champ[2]-16,HORIZONTAL_ALIGNMENT_CENTER)
			texte(champ[1],x+dx+8,100,35,Color.WHITE,true,champ[2]-16,HORIZONTAL_ALIGNMENT_CENTER)
			dx += int(champ[2])
			if dx<520: draw_line(Vector2(x+dx,46),Vector2(x+dx,104),BORD)
	else:
		var x := largeur/2-210
		boite(x,36,420,57)
		damier(x+20,50)
		texte("TEMPS RESTANT",x+65,71,19,PALE)
		texte(donnees.temps,x+232,77,35,Color.WHITE,true,168,HORIZONTAL_ALIGNMENT_RIGHT)

func fil_eliminations() -> void:
	var y := 316 if tactile else 164
	for message: String in donnees.fil:
		var ligne := TextLine.new()
		ligne.add_string(message,GRAS,21)
		ligne.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		ligne.width = minf(590,ceilf(ligne.get_line_width())+1)
		var w := ligne.width+49
		var x := largeur-40-w
		boite(x,y,w,42)
		eclat(Vector2(x+22,y+21),9,CITRON)
		ligne.draw(get_canvas_item(),Vector2(x+39,y+28-ligne.get_line_ascent()),Color.WHITE)
		y += 48
