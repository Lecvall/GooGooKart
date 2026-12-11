class_name EcranChargement
extends CanvasLayer

## Écran de chargement : un libellé et une seule barre de progression réelle.
## Sur le web, la page dessine la barre à l’emplacement de %Progression : son reflet est
## animé par le compositeur du navigateur et continue pendant une compilation WebGL
## synchrone, quand Godot ne peut plus redessiner. Godot place la barre et fixe sa valeur.

var web := OS.has_feature("web")


func _ready() -> void:
	if not web:
		return
	# Garde la place de la barre Godot sans la dessiner : une seule barre à l’écran.
	%Progression.self_modulate.a = 0.0
	JavaScriptBridge.eval("""
		document.getElementById('ggk-chargement')?.remove();
		const barre = document.createElement('div');
		barre.id = 'ggk-chargement';
		barre.style.cssText = 'position:fixed;left:-999px;top:0;width:0;height:0;overflow:hidden;'
			+ 'border-radius:5px;background:#144d40;pointer-events:none;z-index:20';
		const plein = document.createElement('div');
		plein.style.cssText = 'height:100%;background:#d6ff4b;transform:scaleX(0);transform-origin:left;'
			+ 'transition:transform .3s ease-out';
		const reflet = document.createElement('div');
		reflet.style.cssText = 'position:absolute;inset:0;width:30%;will-change:transform;'
			+ 'background:linear-gradient(90deg,transparent,rgba(255,255,255,.55),transparent)';
		barre.append(plein, reflet);
		document.body.appendChild(barre);
		reflet.animate([{transform:'translateX(-100%)'},{transform:'translateX(340%)'}],
			{duration:1100,iterations:Infinity});
	""")
	get_viewport().size_changed.connect(_placer)
	%Progression.resized.connect(_placer)
	%Progression.item_rect_changed.connect(_placer)
	_placer.call_deferred()


func avancer(libelle: String, progression: float) -> void:
	%Etape.text = libelle
	%Progression.value = progression
	if web:
		JavaScriptBridge.eval("(function(b){if(b)b.firstChild.style.transform='scaleX(%f)'})(document.getElementById('ggk-chargement'))"
			% clampf(progression / %Progression.max_value, 0.0, 1.0))


## Recopie le rectangle de %Progression (coordonnées de la fenêtre) en pixels CSS.
func _placer() -> void:
	var barre: ProgressBar = %Progression
	var transformation := barre.get_viewport().get_screen_transform() * barre.get_global_transform_with_canvas()
	var coin := transformation * Vector2.ZERO
	var taille := transformation.get_scale() * barre.size
	JavaScriptBridge.eval("""(function(b){if(!b)return;const r=window.devicePixelRatio||1;
		b.style.left=(%f/r)+'px';b.style.top=(%f/r)+'px';b.style.width=(%f/r)+'px';b.style.height=(%f/r)+'px';
		b.style.borderRadius=(%f/r)+'px'})(document.getElementById('ggk-chargement'))""" % [
		coin.x, coin.y, taille.x, taille.y, 5.0 * transformation.get_scale().y])


func _exit_tree() -> void:
	if web:
		JavaScriptBridge.eval("document.getElementById('ggk-chargement')?.remove()")
