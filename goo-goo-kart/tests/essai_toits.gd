extends SceneTree
## godot --headless --audio-driver Dummy --path goo-goo-kart -s res://tests/essai_toits.gd

var echecs := 0

func verifier(condition: bool, message: String) -> void:
    if not condition:
        printerr(message)
        echecs += 1

func _initialize() -> void:
    essayer.call_deferred()

func essayer() -> void:
    var arene := load("res://arenes/toits/toits.tscn").instantiate() as Node3D
    root.add_child(arene)
    await physics_frame
    await physics_frame
    verifier(get_nodes_in_group("points_reapparition").size() == 8, "Nombre de départs")
    verifier(get_nodes_in_group("points_cubes").size() == 6, "Nombre de cubes")
    verifier(get_nodes_in_group("emplacements_venerarbre").size() in [3,4], "Nombre de repères du Vénérarbre")
    var monde := arene.get_world_3d().direct_space_state
    var gabarit := BoxShape3D.new()
    gabarit.size = Vector3(.9,.85,1.55)
    for point: Marker3D in get_nodes_in_group("points_reapparition"):
        var requete := PhysicsShapeQueryParameters3D.new()
        requete.shape = gabarit
        requete.transform = point.global_transform.translated(Vector3.UP*.43)
        verifier(monde.intersect_shape(requete).is_empty(), "%s touche un obstacle" % point.name)
        var rayon := PhysicsRayQueryParameters3D.create(point.position,point.position+Vector3.DOWN)
        verifier(not monde.intersect_ray(rayon).is_empty(), "%s sans toit" % point.name)
        var centre := Vector3(-point.position.x,0,-point.position.z).normalized()
        verifier((-point.basis.z).dot(centre) > .99, "%s mal orienté" % point.name)
    # Échantillonne les trois dalles en respectant les pans coupés.
    for dalle in [[Vector2(0,21.5),Vector2(48,17.5),5.,0.],
            [Vector2(-27,-26.5),Vector2(20.5,12),2.,4.],
            [Vector2(27,-26.5),Vector2(20.5,12),2.,4.]]:
        var demi: Vector2 = dalle[1]
        for x in range(-floori(demi.x),floori(demi.x)+1,2):
            for z in range(-floori(demi.y),floori(demi.y)+1,2):
                if abs(x)+abs(z) >= demi.x+demi.y-float(dalle[2])-.1:
                    continue
                var position := Vector3(dalle[0].x+x,dalle[3]+.25,dalle[0].y+z)
                var sol := PhysicsRayQueryParameters3D.create(position,position+Vector3.DOWN*.6,1)
                verifier(not monde.intersect_ray(sol).is_empty(), "Trou dans la dalle en %s" % position)
    for trajet in [[Vector3(0,.7,36),Vector3(0,.7,41)],
            [Vector3(-27,12,-30),Vector3(-27,12,-38)],
            [Vector3(27,12,-30),Vector3(27,12,-38)]]:
        var sonde := PhysicsRayQueryParameters3D.create(trajet[0],trajet[1],1)
        verifier(not monde.intersect_ray(sonde).is_empty(), "Décor transparent au rayon caméra")
    # Chaque modèle saute lancé à sa vitesse de pointe, puis en arrivant à 11 m/s,
    # au milieu du couloir et sur ses bords.
    var appel := Vector3(26,4.1,0)
    for x in [-1,1]:
        for modele in ["leger","standard","lourd"]:
            for decalage in [-2.4,0.,2.4]:
                for elan in [INF,11.]:
                    var sauteur := load("res://karts/kart.tscn").instantiate() as Kart
                    sauteur.stats = load("res://karts/stats/%s.tres" % modele)
                    sauteur.commandes = KartInput.new()
                    sauteur.add_child(sauteur.commandes)
                    sauteur.commandes.gaz = minf(1.,elan/sauteur.stats.vitesse_max)
                    sauteur.position = appel*Vector3(x,1,1)+Vector3.BACK*((-21.6 if x < 0 else -31.4)+decalage)
                    sauteur.rotation.y = x*PI/2.
                    root.add_child(sauteur)
                    var pose := false
                    var apogee := 0.
                    var envol := NAN
                    for i in 300:
                        await physics_frame
                        apogee = maxf(apogee,sauteur.position.y)
                        if is_nan(envol) and not sauteur.au_sol and sauteur.position.y > 6.:
                            envol = sauteur.position.x
                        if sauteur.position.x*x < -7 and sauteur.au_sol and sauteur.position.y > 3.8:
                            pose = true
                            break
                    verifier(pose and apogee > 7.3, "Saut manqué : %s, côté %s, décalage %s, élan %s, position %s" % [modele,x,decalage,elan,sauteur.position])
                    if x < 0 and decalage == 0.:
                        print("Saut ",modele," élan ",elan," : sommet %.2f m, envol x=%.2f, posé x=%.2f, %.1f m/s" % [apogee,envol,sauteur.position.x,sauteur.velocity.length()])
                    sauteur.free()
    for x in [-1,1]:
        var kart := load("res://karts/kart.tscn").instantiate() as Kart
        kart.commandes = KartInput.new()
        kart.add_child(kart.commandes)
        kart.commandes.gaz = 1.
        root.add_child(kart)
        kart.position = Vector3(x*17.7,.12,10)
        kart.rotation.y = -x*atan(7./18.)
        kart.velocity = -kart.basis.z*12.
        var traverse := false
        for i in 240:
            await physics_frame
            if kart.position.z < -15 and kart.au_sol and kart.position.y > 3.8:
                traverse = true
                break
        verifier(traverse, "Passerelle impraticable du côté %s" % x)
        # Le kart actualise son point sûr quand ses roues touchent un toit.
        kart.commandes.gaz = 0.
        kart.reapparaitre(arene.get_node("Depart1").global_transform)
        kart.position = Vector3(0,-26,-8)
        await physics_frame
        await physics_frame
        verifier(kart.position.distance_to(arene.get_node("Depart1").position)<1., "Retour après chute")
        kart.free()
    verifier_couloirs(arene)
    await eprouver_obstacles(arene)
    print("Contrôle des repères, collisions et sauts en kart · ", echecs, " échec(s)")
    quit(int(echecs > 0))

# Isole chaque forme pour que le sol ou un garde-corps voisin ne puisse
# masquer une collision manquante. Le déplacement utilise la capsule du kart.
func eprouver_obstacles(arene: Node3D) -> void:
    var piste := StaticBody3D.new()
    root.add_child(piste)
    var kart := load("res://karts/kart.tscn").instantiate() as Kart
    root.add_child(kart)
    kart.set_physics_process(false)
    var essais := 0
    # Chaque pièce porte ses volumes : le corps prend le nom de la forme.
    for original: CollisionShape3D in arene.find_children("*", "CollisionShape3D", true, false):
        if not original.get_parent() is StaticBody3D:
            continue
        var nom := String(original.get_parent().name)
        if nom.begins_with("Toiture") or nom.begins_with("Facade") or nom.begins_with("Passerelle") or nom.begins_with("Tremplin"):
            continue
        var forme := original.shape as ConvexPolygonShape3D
        var limites := AABB(forme.points[0],Vector3.ZERO)
        for point in forme.points:
            limites = limites.expand(point)
        var centre := limites.get_center()
        var axe := Vector3.RIGHT if limites.size.x < limites.size.z else Vector3.BACK
        var largeur := limites.size.dot(axe)
        var copie := CollisionShape3D.new()
        copie.shape = forme
        copie.position = Vector3(200,20,200)-centre
        piste.add_child(copie)
        await physics_frame
        for sens in [-1,1]:
            kart.position = Vector3(200,19.58,200)+axe*sens*(largeur*.5+2.)
            var touche := false
            for pas in ceili((largeur+4.)*60./28.):
                var impact := kart.move_and_collide(-axe*sens*28./60.)
                if impact and impact.get_collider() == piste:
                    touche = true
                    break
            verifier(touche, "Traversée à 28 m/s de %s, sens %s" % [nom,sens])
            essais += 1
        copie.free()
    print(essais, " impacts à 28 m/s vérifiés")
    kart.free()
    piste.free()

# Les enveloppes des groupes incluent toutes leurs collisions, y compris les
# pieds des cuves et les caisses empilées. La distance est mesurée bord à bord.
func verifier_couloirs(arene: Node3D) -> void:
    var centres := [Vector2(-34.5,11),Vector2(-16,11),Vector2(16,11),Vector2(34.5,11),
        Vector2(-34.5,25),Vector2(-16,25),Vector2(16,25),Vector2(34.5,25)]
    var enveloppes := {}
    for original: CollisionShape3D in arene.find_children("*", "CollisionShape3D", true, false):
        var corps := String(original.get_parent().name)
        var famille := corps.trim_suffix(str(corps.to_int()))
        if famille not in ["Ventilation","Edicule","SocleCuve","Reservoir","Caisse","TuyauBas"]:
            continue
        var forme := original.shape as ConvexPolygonShape3D
        var limites := AABB(original.global_transform * forme.points[0],Vector3.ZERO)
        for point in forme.points:
            limites = limites.expand(original.global_transform * point)
        var centre := Vector2(limites.get_center().x,limites.get_center().z)
        if centre.y < 0:
            continue
        verifier(limites.size[limites.size.min_axis_index()] >= .5, "Collision mince : %s" % arene.get_path_to(original))
        var indice := 0
        for i in centres.size():
            if centre.distance_to(centres[i]) < centre.distance_to(centres[indice]):
                indice = i
        var sol := Rect2(limites.position.x,limites.position.z,limites.size.x,limites.size.z)
        enveloppes[indice] = sol.merge(enveloppes[indice]) if enveloppes.has(indice) else sol
    verifier(enveloppes.size() == 8,"Nombre de groupes de couverts sur le toit sud")
    var minimum := INF
    for i: int in enveloppes:
        var a: Rect2 = enveloppes[i]
        verifier(not a.intersects(Rect2(-10,12,20,19)), "Centre encombré")
        for j: int in enveloppes:
            if j <= i:
                continue
            var b: Rect2 = enveloppes[j]
            var ecart := (a.position-b.end).max(b.position-a.end).max(Vector2.ZERO)
            minimum = minf(minimum,ecart.length())
    verifier(minimum >= 8., "Passage inférieur à 8 m")
    print("Couverts au sud : ",enveloppes.size(),", passage minimal : %.2f m" % minimum)
