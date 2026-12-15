## XDG_DATA_HOME=$(mktemp -d) godot --headless --audio-driver Dummy -s tests/essai_option_voix.gd -- --profil-isole
## Ne touche jamais le profil habituel ; exige explicitement un profil de test isolé.
extends SceneTree

class PouvoirsMuets extends Node:
	signal voix_effet(n: int, fahhh: bool)
	signal ordre_donne(id: int, ordre: int)
	signal replique_sbire(id: int)
	var effets := {}

class ArbreMuet extends Node:
	signal charge_ramassee(point: Vector3)

var erreurs := 0
var controles := 0

func _initialize() -> void:
	essayer.call_deferred()

func verifier(ok: bool, texte: String) -> void:
	controles += 1
	if not ok:
		erreurs += 1
		push_error(texte)

func essayer() -> void:
	var profil := OS.get_environment("XDG_DATA_HOME")
	if "--profil-isole" not in OS.get_cmdline_user_args() or profil.is_empty() \
			or not OS.get_user_data_dir().begins_with(profil + "/"):
		printerr("Refus : lancer avec XDG_DATA_HOME temporaire et -- --profil-isole")
		quit(2)
		return
	var commandes := root.get_node("Commandes")
	if FileAccess.file_exists(commandes.FICHIER):
		printerr("Refus : le profil de test contient déjà des réglages")
		quit(2)
		return
	var bus := AudioServer.get_bus_index("Voix")
	var cfg := ConfigFile.new()
	verifier(not FileAccess.file_exists(commandes.FICHIER), "Profil de test neuf")
	verifier(not commandes.voix_enregistrees and AudioServer.is_bus_mute(bus), "Désactivées sans configuration")
	var niveaux := {"Master": .8, "Sons": .6, "Musique": .4, "Voix": .7}
	for nom in niveaux:
		cfg.set_value("audio", nom, niveaux[nom])
	verifier(cfg.save(commandes.FICHIER) == OK, "Ancienne configuration écrite")
	commandes.voix_enregistrees = true
	commandes.charger_reglages()
	verifier(not commandes.voix_enregistrees and AudioServer.is_bus_mute(bus), "Ancienne configuration : opt-in obligatoire même avec volume Voix")
	verifier(commandes.changer_voix_enregistrees(0) == "Désactivées", "Lecture du réglage sans activation")
	verifier(cfg.load(commandes.FICHIER) == OK and not cfg.has_section_key("audio", "voix_enregistrees"), "Lecture sans écriture de préférence")

	var partie := Node3D.new()
	var pouvoirs := PouvoirsMuets.new()
	pouvoirs.name = "Pouvoirs"
	partie.add_child(pouvoirs)
	var arbre := ArbreMuet.new()
	arbre.name = "Venerarbre"
	partie.add_child(arbre)
	root.add_child(partie)
	var voix = load("res://partie/voix.gd").new()
	partie.add_child(voix)
	var kart := Node3D.new()
	partie.add_child(kart)
	verifier(voix._jouer(kart, voix.GLISSE, 0) == null, "Aucun enregistrement démarré lorsque désactivé")
	# Ces lecteurs ne passent pas par Voix et doivent continuer à jouer.
	var effet := AudioStreamPlayer.new()
	effet.bus = "Sons"
	effet.stream = root.get_node("Sons").flux("moteur")
	partie.add_child(effet)
	effet.play()
	var musique := AudioStreamPlayer.new()
	musique.bus = "Musique"
	musique.stream = load("res://ui/musique/accueil.ogg")
	partie.add_child(musique)
	musique.play()
	verifier(commandes.changer_voix_enregistrees(1) == "Activées" and not AudioServer.is_bus_mute(bus), "Activation immédiate")
	var lecteur: AudioStreamPlayer3D = voix._jouer(kart, voix.GLISSE, -4)
	verifier(lecteur != null and lecteur.playing and lecteur.get_parent() == kart, "Enregistrement joué sur le kart")
	voix.glisses[1] = {"lecteur": lecteur, "flux": lecteur.stream, "db": -4, "gain": 1.0}
	voix.set_physics_process(true)
	verifier(cfg.load(commandes.FICHIER) == OK and cfg.get_value("audio", "voix_enregistrees", false), "Activation persistante")
	commandes.voix_enregistrees = false
	commandes.charger_reglages()
	verifier(commandes.voix_enregistrees and not AudioServer.is_bus_mute(bus), "Activation relue")
	lecteur = voix._jouer(kart, voix.GLISSE, -4)
	voix.glisses[2] = {"lecteur": lecteur, "flux": lecteur.stream, "db": -4, "gain": 1.0}
	voix.set_physics_process(true)
	commandes.changer_voix_enregistrees(-1)
	verifier(not lecteur.playing and AudioServer.is_bus_mute(bus), "Désactivation : arrêt immédiat du lecteur reparenté")
	verifier(voix.glisses.is_empty() and not voix.is_physics_processing(), "Désactivation : fondu arrêté")
	verifier(voix._jouer(partie, voix.ARBRE, 0) == null, "Événements d’arène également désactivés")
	commandes.voix_enregistrees = true
	commandes.charger_reglages()
	verifier(not commandes.voix_enregistrees and AudioServer.is_bus_mute(bus), "Désactivation persistante relue")
	verifier(effet.playing and musique.playing, "Musique et effets restent en lecture")
	for nom in niveaux:
		var index := AudioServer.get_bus_index(nom)
		verifier(is_equal_approx(AudioServer.get_bus_volume_linear(index), niveaux[nom]), "Volume préservé : " + nom)
		if nom != "Voix":
			verifier(not AudioServer.is_bus_mute(index), "Bus préservé : " + nom)
	verifier(DirAccess.remove_absolute(ProjectSettings.globalize_path(commandes.FICHIER)) == OK, "Suppression de la configuration de test")
	commandes.voix_enregistrees = true
	commandes.charger_reglages()
	verifier(not commandes.voix_enregistrees and AudioServer.is_bus_mute(bus), "Configuration absente après rechargement : désactivées")
	for lecteur_audio in [effet, musique] + voix.lecteurs:
		lecteur_audio.stop()
		lecteur_audio.stream = null
	await create_timer(.15).timeout
	partie.free()
	print("Option voix : %d contrôles, %d erreur(s)" % [controles, erreurs])
	quit(1 if erreurs else 0)
