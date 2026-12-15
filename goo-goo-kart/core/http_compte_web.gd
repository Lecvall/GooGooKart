extends RefCounted
## fetch explicite : le navigateur doit refuser la redirection AVANT tout renvoi du corps.
signal termine(reponse: Array)
var rappel: JavaScriptObject

func envoyer(url: String, methode: String, entetes: Dictionary, corps: String) -> Array:
	rappel = JavaScriptBridge.create_callback(_recevoir)
	var fonction: JavaScriptObject = JavaScriptBridge.create_object("Function", "url", "method", "headers", "body", "done", """
const abort = new AbortController();
const timeout = setTimeout(() => abort.abort(), 8000);
fetch(url, {method, headers: JSON.parse(headers), body: method === 'GET' ? undefined : body,
    credentials: 'same-origin', redirect: 'error', signal: abort.signal})
  .then(async response => {
    const text = await response.text();
    if (text.length > 1048576) throw new Error('taille');
    done([0, response.status, text]);
  }).catch(() => done([1, 0, ''])).finally(() => clearTimeout(timeout));
""")
	fonction.call("call", null, url, methode, JSON.stringify(entetes), corps, rappel)
	var reponse: Array = await termine
	rappel = null
	return reponse

func _recevoir(arguments: Array) -> void:
	var resultat = arguments[0]
	termine.emit([int(resultat[0]), int(resultat[1]), String(resultat[2])])
