extends Node

func _ready() -> void:
	preload("res://core/banc.gd").marquer("moteur")
	var solo_web := OS.has_feature("web") and bool(JavaScriptBridge.eval(
		"new URLSearchParams(location.search).get('solo') === '1'"))
	if solo_web or "--solo" in OS.get_cmdline_user_args():
		lancer_solo.call_deferred()
	else:
		get_tree().change_scene_to_file.call_deferred("res://ui/menu.tscn")

func lancer_solo() -> void:
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	var partie: Node = load("res://partie/partie.tscn").instantiate()
	partie.serveur = true
	partie.solo = true
	get_tree().root.add_child(partie)
	get_tree().current_scene = partie
	partie.quitter.connect(get_tree().quit)
	queue_free()
	if OS.has_feature("web"):
		await RenderingServer.frame_post_draw
		JavaScriptBridge.eval("window.ggkPret?.()")
