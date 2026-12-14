extends RefCounted

const MODELE := preload("res://karts/visual/modele_skart.tscn")
const RECHARGE_PAR_DEFAUT := 30
const FICHES := [
	{"id": &"googoo", "nom": "GooGoo", "casque": "#35a03c", "combinaison": "#f5c518",
		"modele": preload("res://karts/visual/modele_googoo.tscn"),
		"description": "La mascotte du jeu, un gars qui vomit.",
		"pouvoir": "Flaque de vomi", "effet": "Projette trois flaques de vomi : 18 dégâts au contact, direction inversée et vitesse réduite de 30 % pendant 3 s.",
		"pouvoir_course": "Flaques · −30 %", "effet_course": "Jette jusqu’à trois flaques devant ou derrière. Elles restent 6 s et ralentissent chaque rival de 30 % pendant 1,5 s.",
		"recharge": 24},
	{"id": &"aleatoire", "nom": "Aléatoire", "casque": "#d8d8d8", "combinaison": "#454545",
		"modele": preload("res://karts/visual/modele_aleatoire.tscn"),
		"description": "Une tête pixelisée façon JPEG mal compressé.",
		"pouvoir": "Tirage au sort", "effet": "Découvre le googoo time tiré au hasard avant de le lancer.",
		"pouvoir_course": "Tirage Course", "effet_course": "Découvre à l’avance lequel des sept autres GooGoo Times de Course tu vas lancer.",
		"recharge": RECHARGE_PAR_DEFAUT},
	{"id": &"hmigo", "nom": "Hmigo", "casque": "#f7c52b", "combinaison": "#5fae2f",
		"modele": preload("res://karts/visual/modele_hmigo.tscn"),
		"description": "C’est Hmigo.",
		"pouvoir": "Hmigooo", "effet": "Étire ses bras sur les côtés en criant « Hmigooo » et inflige 35 dégâts aux joueurs touchés en les paralysant brièvement.",
		"pouvoir_course": "Hmigooo · 0,5 s", "effet_course": "Tends les bras sur 7 m de chaque côté et paralyse tes rivaux pendant 0,5 s.",
		"recharge": RECHARGE_PAR_DEFAUT},
	{"id": &"remy", "nom": "Rémy Gerbe-bille", "casque": "#f3bf7b", "combinaison": "#7b3b32",
		"modele": preload("res://karts/visual/modele_remy.tscn"),
		"description": "Une grosse gerbille en tenue de cuisinier.",
		"pouvoir": "Rémy à tête chercheuse", "effet": "Lance un Rémy vers l’avant ou l’arrière qui s’accroche à sa cible et lui impose ses ordres.",
		"pouvoir_course": "Lève le pied !", "effet_course": "Rémy poursuit un rival devant ou derrière toi et réduit sa vitesse de 35 % pendant 1,5 s.",
		"recharge": RECHARGE_PAR_DEFAUT},
	{"id": &"margeniol", "nom": "Margeniol-Gardenwarfer II", "nom_court": "Margeniol II", "casque": "#dde3b5", "combinaison": "#48542a",
		"modele": preload("res://karts/visual/modele_margeniol.tscn"),
		"description": "Un squelette obèse en couvre-chef militaire.",
		"pouvoir": "Frappe aérienne", "effet": "Immobilise le kart et vise depuis le ciel : 3 bouteilles-missiles, 40 dégâts au centre sur 4 m. Souris + clic gauche ou E ; sticks + R2 ou bouton objet ; sur téléphone, touche le sol. 8 s pour tirer.",
		"pouvoir_course": "Frappe en roulant", "effet_course": "Trois impacts à {0}, {1} et {2} m devant toi après 0,9 s. Dans un rayon de 3 m, les rivaux perdent 35 % de vitesse pendant 1,5 s.",
		"recharge": RECHARGE_PAR_DEFAUT},
	{"id": &"vinaigre", "nom": "Vinaigre Balzamik", "casque": "#d8ac64", "combinaison": "#582849",
		"modele": preload("res://karts/visual/modele_vinaigre.tscn"),
		"description": "Une tortue tsar de Russie à l’air très influent.",
		"pouvoir": "Les sbires", "effet": "Envoie six tortues qui rebondissent et heurtent les karts adverses.",
		"pouvoir_course": "Les sbires · −45 %", "effet_course": "Envoie six tortues qui rebondissent pendant 6 s. Chaque contact ralentit un rival de 45 % pendant 1 s.",
		"recharge": RECHARGE_PAR_DEFAUT},
	{"id": &"carbo", "nom": "Carbo-man", "casque": "#fff0c2", "combinaison": "#e0c58b",
		"modele": preload("res://karts/visual/modele_carbo.tscn"),
		"description": "Un humain tout à fait normal, couvert de sauce.",
		"pouvoir": "Ventre-glisse", "effet": "Quitte son kart pour glisser plus vite un moment et paralyse les adversaires heurtés, avec des dégâts en Bataille.",
		"pouvoir_course": "Ventre-glisse · 2 s", "effet_course": "Glisse en turbo pendant 2 s. Les rivaux heurtés perdent 25 % de vitesse pendant 1 s.",
		"recharge": RECHARGE_PAR_DEFAUT},
	{"id": &"dj_alpinus", "nom": "DJ Alpinus", "casque": "#62d2d2", "combinaison": "#38356c",
		"modele": preload("res://karts/visual/modele_dj_alpinus.tscn"),
		"description": "Un gorille cool à lunettes, sujet aux spasmes, avec un skateboard planté dans le crâne.",
		"pouvoir": "Onde de choc", "effet": "Frappe et repousse les karts dans un rayon de 18 m. Les victimes dansent 7 s et leurs objets partent au hasard.",
		"pouvoir_course": "Onde dansante", "effet_course": "Fais danser les rivaux à moins de 10 m et réduis leur vitesse de 25 % pendant 1,5 s.",
		"recharge": RECHARGE_PAR_DEFAUT},
]

static func nom_affiche(pseudo: String) -> String:
	for fiche: Dictionary in FICHES:
		if pseudo == fiche.nom or pseudo == "Bot " + fiche.nom:
			return fiche.get("nom_court", fiche.nom)
	return pseudo

static func id(indice: int) -> StringName:
	return FICHES[indice].id if valide(indice) else &""

static func fiche_par_id(pilote: StringName) -> Dictionary:
	for fiche: Dictionary in FICHES:
		if fiche.id == pilote:
			return fiche
	return {}


static func nom_pouvoir(fiche: Dictionary, course: bool) -> String:
	return fiche.get("pouvoir_course", fiche.pouvoir) if course else fiche.pouvoir

static func texte_recharge(fiche: Dictionary) -> String:
	return "Recharge %d s" % fiche.recharge if fiche.recharge > 0 else ""


static func portrait(indice: int) -> String:
	return "res://ui/vitrine/pilotes/%s.webp" % id(indice)

static func valide(indice: int) -> bool:
	return indice >= 0 and indice < FICHES.size()

static func skin(indice: int) -> KartSkin:
	var fiche: Dictionary = FICHES[indice]
	var apparence := KartSkin.new()
	apparence.nom = fiche.nom
	apparence.modele = fiche.get("modele", MODELE)
	apparence.couleurs = {"Helmet": Color(fiche.casque), "Accent": Color(fiche.casque),
		"Suit": Color(fiche.combinaison)}
	return apparence
