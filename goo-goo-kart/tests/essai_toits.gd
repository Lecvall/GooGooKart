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
    for trajet in [[Vector3(0,.7,32),Vector3(0,.7,39)],
            [Vector3(-27,12,-27),Vector3(-27,12,-34)],
            [Vector3(27,12,-27),Vector3(27,12,-34)]]:
        var sonde := PhysicsRayQueryParameters3D.create(trajet[0],trajet[1],1)
        verifier(not monde.intersect_ray(sonde).is_empty(), "Décor transparent au rayon caméra")
    for x in [-1,1]:
        var kart := load("res://karts/kart.tscn").instantiate() as Kart
        kart.commandes = KartInput.new()
        kart.add_child(kart.commandes)
        kart.commandes.gaz = 1.
        kart.position = Vector3(x*23,4.1,-23)
        kart.rotation.y = x*PI/2.
        kart.velocity = Vector3(-x*24.,0,0)
        root.add_child(kart)
        var arrive := false
        for i in 150:
            await physics_frame
            if kart.position.x*x < -15 and kart.au_sol and kart.position.y > 3.8:
                arrive = true
                break
        verifier(arrive, "Saut manqué depuis le côté %s, position %s" % [x,kart.position])
        kart.position = Vector3(x*14.9,.12,7)
        kart.rotation.y = -x*atan(8.5/16.)
        kart.velocity = -kart.basis.z*12.
        var traverse := false
        for i in 150:
            await physics_frame
            if kart.position.z < -14 and kart.au_sol and kart.position.y > 3.8:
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
    print("Contrôle des repères, collisions et sauts en kart · ", echecs, " échec(s)")
    quit(int(echecs > 0))
