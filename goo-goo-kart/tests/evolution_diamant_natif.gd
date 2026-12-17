extends "res://tests/evolution_diamant.gd"
## Même création native qu’en solo : un humain immobile et quatre fantômes.
## Configuration locale JSON par GGK_DIAMANT_ENTRAINEMENT ; les arguments
## après -- restent ceux de la partie, comme dans le banc du quatuor.
var guide_cible := false

func lancer() -> void:
	if "--fantomes-physiques" not in OS.get_cmdline_user_args():
		push_error("Entraînement physique : ajouter --fantomes-physiques après --")
		quit(2)
		return
	var cfg: Dictionary = JSON.parse_string(OS.get_environment("GGK_DIAMANT_ENTRAINEMENT"))
	guide_cible = cfg.get("guide",false)
	circuit = cfg.circuit
	cc = int(cfg.cc)
	relance = cfg.get("relance", false)
	compagnons = true
	amorce = load(cfg.amorce)
	rng.seed = int(cfg.get("graine",736))
	dossier = String(cfg.dossier).path_join("%s_%d%s_natif" % [circuit,cc,"_relance" if relance else ""])
	DirAccess.make_dir_recursive_absolute(dossier)
	nombre = amorce.portes.size()
	pas = 2 if circuit=="googoo" else 5
	var chemin := dossier.path_join("population.dat")
	if FileAccess.file_exists(chemin):
		var f := FileAccess.open(chemin,FileAccess.READ)
		var sauvegarde: Array = f.get_var()
		iteration=sauvegarde[0]
		rng.state=sauvegarde[1]
		population=sauvegarde[2]
		archives=sauvegarde[3]
	while iteration<int(cfg.evaluations):
		var t := Trace.new()
		t.secteurs=enfant()
		t.profil=t.secteurs[0]
		var score: int=await mesurer(t)
		var record: bool=score<5000 and (population.is_empty() or score<population[0][0])
		if record:
			assert(ResourceSaver.save(t,dossier.path_join("candidat.res"),ResourceSaver.FLAG_COMPRESS)==OK)
			assert(DirAccess.rename_absolute(dossier.path_join("candidat.res"),dossier.path_join("champion.res"))==OK)
		print("%s %d %s secteurs=%d %s" % [circuit,iteration,"%.3f s" % (score/60.0) if score<5000 else "incomplet",t.portes.size(),"*" if record else ""])
		population.append([score,t.secteurs])
		population.sort_custom(func(a,b):return a[0]<b[0])
		if population.size()>8:population.pop_back()
		iteration+=1
		var f := FileAccess.open(chemin,FileAccess.WRITE)
		f.store_var([iteration,rng.state,population,archives])
		f.close()
	quit(0 if population[0][0]<5000 else 1)

func mesurer(t: Trace) -> int:
	if is_instance_valid(partie):
		partie.free()
		await process_frame
	seed(441)
	root.get_node("Compte").url_api="http://127.0.0.1:1/api"
	partie=load("res://partie/partie.tscn").instantiate()
	partie.serveur=true
	partie.solo=true
	root.add_child(partie)
	while partie.phase not in ["balade","depart"]:
		await physics_frame
	course=partie.course
	if partie.phase=="balade":course.basculer_pret()
	while partie.phase!="depart":await physics_frame
	for k: Kart in partie.get_node("Karts").get_children():
		if not k.fantome:k.commandes.suspendu=true
		elif k.get_meta("bot_medaille","")=="diamant":kart=k
	var id_diamant: int=int(str(kart.name))
	var pilote: Node=kart.commandes
	if relance:
		partie.fin_ms=0
		while partie.phase=="depart":await physics_frame
		for i in 30:await physics_frame
		assert(course.peut_recommencer())
		course.demander_recommencer()
		t.points.clear()
		t.volant.clear()
		t.boutons.clear()
		t.portes.clear()
	# Le préchauffage utilise le pilote livré, comme la vraie relance.
	# Le candidat ne prend les commandes qu’après la remise en grille native.
	pilote.enregistrer=true
	pilote.trace=t
	remplacements=0
	kart.replace.connect(func():remplacements+=1)
	partie.fin_ms=0
	var e: Dictionary=course.pilotes[id_diamant]
	var precedent:=0
	var dernier:=0
	for attente in 5400:
		await physics_frame
		if partie.phase=="depart":continue
		var tick: int=course.pas-1
		if remplacements or tick-precedent>360:break
		if t.portes.size()!=dernier:
			dernier=t.portes.size()
			precedent=tick
			var porte:=dernier-1
			if porte>0 and porte%pas==0:
				var cout:=tick-0.32*kart.vitesse_avant-0.75*kart.aura.points-5*kart.turbo_restant
				if not archives.has(porte) or cout<archives[porte][0]:archives[porte]=[cout,t.secteurs.slice(0,2*porte)]
		if e.temps:
			if e.passages.size()==course.tours and t.portes.size()==nombre and absi(t.points.size()-tick)<=1:
				return tick
			break
	return 5000+nombre-t.portes.size()

## Les cordes ne changent pas un guide enregistré : concentrer la recherche
## sur anticipation, freinage et décisions de drift effectivement utilisées.
func enfant() -> PackedVector4Array:
	if not guide_cible:
		return super.enfant()
	if iteration==0 or population.is_empty():
		return amorce.secteurs.duplicate()
	var parent := mini(rng.randi_range(0,mini(3,population.size()-1)),rng.randi_range(0,mini(3,population.size()-1)))
	var genes: PackedVector4Array=population[parent][1].duplicate()
	for m in rng.randi_range(1,3):
		var debut:=rng.randi_range(0,nombre-1)
		var taille:=rng.randi_range(1,6)
		var choix: int=[4,4,4,5,2,3][rng.randi_range(0,5)]
		if rng.randf()<0.12:
			debut=0
			taille=nombre
			choix=4
		var ecart:=rng.randfn(0.0,0.10 if choix==4 else 0.22)
		for i in range(debut,mini(nombre,debut+taille)):
			var v: float=genes[2*i+choix/4][choix%4]+ecart
			if choix==3:
				v=float(rng.randi_range(1,3))
			genes[2*i+choix/4][choix%4]=clampf(v,0.5 if choix==4 else 0.1 if choix==2 else 1.0,2.2 if choix==4 else 3.0)
	return genes
