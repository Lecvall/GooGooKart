extends CanvasLayer

# Le compositeur du navigateur continue cette translation pendant une compilation
# WebGL synchrone. La barre Godot indique l’étape réellement atteinte.
func _ready() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("""
			const rail = document.createElement('div');
			rail.id = 'ggk-chargement';
			rail.style.cssText = 'position:fixed;inset:auto 0 0;height:5px;overflow:hidden;pointer-events:none;z-index:20';
			const trait = document.createElement('div');
			trait.style.cssText = 'height:100%;width:25%;background:#d6ff4b;will-change:transform';
			rail.appendChild(trait);
			document.body.appendChild(rail);
			trait.animate([{transform:'translateX(-100%)'},{transform:'translateX(400%)'}],
				{duration:1250,iterations:Infinity});
		""")

func _exit_tree() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("document.getElementById('ggk-chargement')?.remove()")
