extends SceneTree
const Trace := preload("res://bots/trace.gd")
func _initialize():
	compiler.call_deferred()
func compiler():
	var args := OS.get_cmdline_user_args()
	var c: String = args[0]
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[1]))
	var b := Marshalls.base64_to_raw(d.trace)
	var n: int = (b.size()-4)/28
	assert(b[0]==0x47 and b[1]==0x54 and b[2]==1 and b[3]==3)
	var t := Trace.new()
	for i in n:
		var k := 4+i*28
		assert(i==0 or (b[k+25]&128)==0)
		var a := Vector3(b.decode_float(k),b.decode_float(k+4),b.decode_float(k+8))
		var suivant := mini(i+1,n-1)
		var l := 4+suivant*28
		var z := Vector3(b.decode_float(l),b.decode_float(l+4),b.decode_float(l+8))
		for j in (3 if i+1<n else 1):
			t.points.append(a.lerp(z,float(j)/3))
			t.volant.append(b.decode_s8(k+21)/127.0)
			t.boutons.append(int((b[k+24]&16)!=0)+2*int((b[k+24]&32)!=0 and j==0)+4*int(b[k+23]>127))
	var ancien: Trace = load("res://bots/diamant_guides/%s_1000.res" % c)
	t.secteurs=ancien.secteurs.duplicate()
	t.profil=ancien.profil
	var partie=load("res://partie/partie.tscn").instantiate()
	partie.serveur=true
	partie.joueurs_min=1
	root.add_child(partie)
	partie.charger_course("res://modes/course/%s/%s.tscn" % [c,c],int(d.cylindree),true)
	var course: Node=partie.course
	var piste: Path3D=course.piste
	var total: int=piste.portes.size()*course.tours
	t.portes.append(0)
	var fin := false
	var longueur: float=piste.curve.get_baked_length()
	var initial: Vector3=course.bifurcation.projeter(t.points[0]) if course.bifurcation else t.points[0]
	var ancien_d: float=piste.curve.get_closest_offset(piste.to_local(initial))
	for i in range(1,t.points.size()):
		var suivant: int=t.portes.size()%piste.portes.size()
		var porte: Marker3D=piste.portes[suivant]
		var precedent: Vector3=course.bifurcation.projeter(t.points[i-1]) if course.bifurcation else t.points[i-1]
		var actuel: Vector3=course.bifurcation.projeter(t.points[i]) if course.bifurcation else t.points[i]
		var a := porte.to_local(precedent)
		var z := porte.to_local(actuel)
		var franchie := false
		if a.z>=0 and z.z<0:
			var p := a.lerp(z,a.z/(a.z-z.z))
			franchie = absf(p.x)<=piste.largeur/2 and absf(p.y)<=3
		var d_local: float=piste.curve.get_closest_offset(piste.to_local(actuel))
		var variation := wrapf(d_local-ancien_d,-longueur/2,longueur/2)
		var vers_porte := wrapf(piste.distances[suivant]-ancien_d,-longueur/2,longueur/2)
		var glisse := variation>0 and variation<8 and vers_porte>0 and vers_porte<=variation
		ancien_d=d_local
		if franchie or glisse:
			if t.portes.size()==total:
				fin=true
				break
			t.portes.append(i)
	print("GUIDE GEOMETRIQUE ",c," portes=",t.portes.size(),"/",total," fin=",fin)
	if t.portes.size()!=total or not fin:
		quit(1)
		return
	assert(ResourceSaver.save(t,args[2],ResourceSaver.FLAG_COMPRESS)==OK)
	quit()
