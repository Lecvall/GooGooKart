## Scénario local activé par --banc-reseau sur les deux pairs.
extends Node

@onready var partie := get_parent()
@onready var combat := partie.get_node("Combat")
@onready var pouvoirs := partie.get_node("Pouvoirs")
var prochain := 0
var dernier_tir := 0
var dernier_pouvoir := 0
var synchronisation: MultiplayerSynchronizer

func _physics_process(_delta: float) -> void:
	if partie.get_node("Karts").get_child_count() != 8 or partie.phase != "en_cours":
		return
	var instant := Time.get_ticks_msec()
	if partie.serveur:
		if instant >= prochain:
			prochain = instant + 4500
			for id: int in combat.etats:
				if id > 0 and combat.etats[id].pv > 0:
					combat.etats[id].arme = "Bouclier"
					combat.publier(id)
		return
	var moi := multiplayer.get_unique_id()
	if not synchronisation:
		for kart in partie.get_node("Karts").get_children():
			if int(str(kart.name)) < 0:
				synchronisation = kart.get_node("Synchronisation")
				synchronisation.synchronized.connect(func(): print("SYNC_BANC ", Time.get_ticks_usec()))
				break
		pouvoirs.effet_declenche.connect(_effet)
	if instant < prochain or not combat.etats.has(moi) or combat.etats[moi].pv <= 0:
		return
	prochain = instant + 500
	if combat.etats[moi].arme == "Bouclier" and instant - dernier_tir > 2000:
		dernier_tir = instant
		combat.demander_tir(pouvoirs.kart(moi))
	if pouvoirs.secondes_recharge(moi) == 0 and instant - dernier_pouvoir > 2000:
		dernier_pouvoir = instant
		pouvoirs.activer.rpc_id(1, false)

func _effet(type: String, cible: int) -> void:
	if cible != multiplayer.get_unique_id():
		return
	var instant := Time.get_ticks_msec()
	if type == "bouclier" and dernier_tir > 0:
		print("TIR_BANC ", instant - dernier_tir)
		dernier_tir = -2000
	if type == "flaque" and dernier_pouvoir > 0:
		print("POUVOIR_BANC ", instant - dernier_pouvoir)
		dernier_pouvoir = -2000
