"""Construit un véritable export Web isolé puis le sert avec une API de compte locale.

Aucun déploiement, import dans le dépôt partagé ni vrai compte.
Lancer avec python3 -u outils/essai_compte_web.py ; parcourir l'URL affichée.
"""
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
import argparse
import json
from pathlib import Path
import shutil
import subprocess
import tempfile
import time
from urllib.parse import urlparse

RACINE = Path(__file__).resolve().parents[1]


def main():
    arguments = argparse.ArgumentParser(description=__doc__)
    arguments.add_argument("--port", type=int, default=0)
    args = arguments.parse_args()
    with tempfile.TemporaryDirectory(prefix="ggk-compte-web-") as temporaire:
        copie = Path(temporaire) / "projet"
        sortie = Path(temporaire) / "web"
        sortie.mkdir()
        etat = dict(session=False, panne=False, comptes=[], restaurations=0, connexions=0,
                    tickets=0, deconnexions=0, redirection_suivie=0, sans_entete=0)

        class API(SimpleHTTPRequestHandler):
            def __init__(self, *args, **kwargs):
                super().__init__(*args, directory=str(sortie), **kwargs)

            def log_message(self, *_):
                pass

            def repondre(self, donnees, statut=200, cookie=None):
                corps = json.dumps(donnees).encode()
                self.send_response(statut)
                self.send_header("Content-Type", "application/json")
                self.send_header("Content-Length", str(len(corps)))
                if cookie:
                    self.send_header("Set-Cookie", cookie)
                self.end_headers()
                self.wfile.write(corps)

            def api(self):
                url = urlparse(self.path)
                chemin = url.path
                auth = "ggk_essai_web=actif" in self.headers.get("Cookie", "") and etat["session"]
                if chemin.startswith("/api/compte/") and self.headers.get("X-GGK-Web") != "1":
                    etat["sans_entete"] += 1
                    return self.repondre(dict(erreur="En-tête Web requis."), 403)
                assert not self.headers.get("Authorization"), "Aucun Bearer dans l'export Web"
                assert "pseudo=" not in self.path and "jeton=" not in self.path
                if chemin == "/api/diagnostic":
                    return self.repondre(etat)
                if chemin == "/api/panne":
                    etat["panne"] = not etat["panne"]
                    return self.repondre(dict(panne=etat["panne"]))
                if chemin == "/api/redirection":
                    self.send_response(307)
                    self.send_header("Location", "/api/interdit")
                    self.end_headers()
                    return
                if chemin == "/api/interdit":
                    etat["redirection_suivie"] += 1
                    return self.repondre({})
                if etat["panne"] and chemin.startswith("/api/compte/"):
                    return self.repondre(dict(erreur="Réseau temporairement indisponible."), 503)
                if chemin in ("/api/compte/connexion", "/api/compte/inscription"):
                    data = json.loads(self.rfile.read(int(self.headers.get("Content-Length", 0))))
                    if data["pseudo"] == "Redirection":
                        self.send_response(307)
                        self.send_header("Location", "/api/interdit")
                        self.end_headers()
                        return
                    etat["session"] = True
                    etat["pseudo"] = data["pseudo"]
                    etat["connexions"] += 1
                    return self.repondre(dict(pseudo=data["pseudo"], expiration=int(time.time()) + 90 * 86400),
                                         cookie="ggk_essai_web=actif; Path=/api; Max-Age=7776000; HttpOnly; Secure; SameSite=Strict")
                if chemin == "/api/compte/moi":
                    etat["restaurations"] += 1
                    return self.repondre(dict(pseudo=etat["pseudo"], expiration=int(time.time()) + 90 * 86400)) if auth else self.repondre(dict(erreur="Session absente."), 401)
                if chemin == "/api/compte/deconnexion":
                    etat["session"] = False
                    etat["deconnexions"] += 1
                    return self.repondre({}, cookie="ggk_essai_web=; Path=/api; Max-Age=0; HttpOnly; Secure; SameSite=Strict")
                if chemin == "/api/compte/ticket":
                    etat["tickets"] += 1
                    return self.repondre(dict(ticket="ticket-web-local")) if auth else self.repondre(dict(erreur="Connexion requise."), 401)
                if chemin == "/api/or":
                    return self.repondre(dict(circuits=["googoo"], total=5, debloque=False)) if auth else self.repondre(dict(erreur="Connexion requise."), 401)
                if chemin == "/api/classement":
                    ligne = dict(rang=1, pseudo=etat.get("pseudo", "Camille"), pilote="dj_alpinus", temps=25000, meilleur=8000, date="2026-12-15")
                    return self.repondre(dict(top=[ligne], personnel=ligne if auth else None))
                if chemin == "/api/salons":
                    return self.repondre([])
                return self.repondre(dict(erreur="Route inconnue."), 404)

            def do_GET(self):
                if urlparse(self.path).path.startswith("/api/"):
                    return self.api()
                return super().do_GET()

            def do_POST(self):
                return self.api()

        with ThreadingHTTPServer(("127.0.0.1", args.port), API) as serveur:
            base = f"http://127.0.0.1:{serveur.server_port}"
            shutil.copytree(RACINE / "goo-goo-kart", copie, copy_function=shutil.copy2)
            script = copie / "core/compte.gd"
            script.write_text(script.read_text().replace("var url_api := API", f"var url_api := {json.dumps(base + '/api')}"))
            # L'export compile le vrai jeu ; seule son origine API est remplacée dans la copie.
            log = Path(temporaire) / "export.log"
            with log.open("w") as journal:
                resultat = subprocess.run(["godot", "--headless", "--path", str(copie), "--export-debug", "Web", str(sortie / "index.html")],
                                          stdout=journal, stderr=subprocess.STDOUT, timeout=180)
            if resultat.returncode:
                raise RuntimeError(log.read_text())
            print(f"EXPORT WEB LOCAL PRÊT : {base}/index.html", flush=True)
            print(f"Journal export : {log}", flush=True)
            serveur.serve_forever()


if __name__ == "__main__":
    main()
