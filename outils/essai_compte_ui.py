"""Client Compte réel, rendu Godot et redémarrages natifs sur un serveur HTTP local.

python3 outils/essai_compte_ui.py --captures captures/compte
"""
import argparse
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
import os
from pathlib import Path
import subprocess
import tempfile
import threading
import time
from urllib.parse import urlparse

RACINE = Path(__file__).resolve().parents[1]


def essayer():
    arguments = argparse.ArgumentParser(description=__doc__)
    arguments.add_argument("--captures", type=Path)
    args = arguments.parse_args()
    etat = dict(panne=False, revoquee=False)
    appels = []

    class API(BaseHTTPRequestHandler):
        def log_message(self, *_):
            pass

        def repondre(self, donnees, statut=200):
            corps = json.dumps(donnees).encode()
            self.send_response(statut)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(corps)))
            self.end_headers()
            self.wfile.write(corps)

        def traiter(self):
            url = urlparse(self.path)
            assert "pseudo=" not in self.path and "jeton=" not in self.path
            auth = self.headers.get("Authorization", "")
            appels.append((url.path, bool(auth)))
            donnees = json.loads(self.rfile.read(int(self.headers.get("Content-Length", 0))) or b"{}")
            if url.path == "/api/redirection":
                self.send_response(302)
                self.send_header("Location", "/api/interdit")
                self.end_headers()
                return
            if url.path in ("/api/compte/connexion", "/api/compte/inscription"):
                if donnees["pseudo"] == "Erreur":
                    return self.repondre(dict(erreur="Pseudo ou mot de passe incorrect."), 403)
                assert donnees == dict(pseudo="Camille", mot_de_passe="MotDePasseLocal12")
                etat["revoquee"] = False
                self.repondre(dict(pseudo="Camille", jeton="jeton-local-uniquement", expiration=int(time.time()) + 90 * 86400))
            elif url.path == "/api/compte/moi":
                if etat["panne"]:
                    self.repondre(dict(erreur="Service temporairement indisponible."), 503)
                elif etat["revoquee"] or not auth:
                    self.repondre(dict(erreur="Session expirée."), 401)
                else:
                    self.repondre(dict(pseudo="Camille", expiration=int(time.time()) + 90 * 86400))
            elif url.path == "/api/compte/deconnexion":
                assert auth
                etat["revoquee"] = True
                self.repondre({})
            elif url.path == "/api/compte/ticket":
                assert auth
                if auth.endswith("expire"):
                    return self.repondre(dict(erreur="Session expirée."), 401)
                if auth.endswith("reseau"):
                    return self.repondre(dict(erreur="Réseau indisponible."), 503)
                self.repondre(dict(ticket="ticket-local-unique"))
            elif url.path == "/api/or":
                assert auth
                self.repondre(dict(circuits=["googoo"], total=5, debloque=False))
            elif url.path == "/api/classement":
                top = [dict(rang=1, pseudo="Camille", pilote="dj_alpinus", temps=25000, meilleur=8000, date="2026-12-15")]
                self.repondre(dict(top=top, personnel=top[0] if auth else None))
            elif url.path == "/api/salons":
                self.repondre([])
            else:
                self.repondre(dict(erreur="Route inconnue."), 404)

        do_GET = traiter
        do_POST = traiter

    with tempfile.TemporaryDirectory(prefix="ggk-compte-") as temporaire:
        with ThreadingHTTPServer(("127.0.0.1", 0), API) as serveur:
            fil = threading.Thread(target=serveur.serve_forever, daemon=True)
            fil.start()
            env = dict(os.environ, XDG_DATA_HOME=temporaire,
                       GGK_COMPTE_URL=f"http://127.0.0.1:{serveur.server_port}/api")
            if args.captures:
                args.captures.mkdir(parents=True, exist_ok=True)
                env["GGK_COMPTE_CAPTURES"] = str(args.captures.resolve())
            for mode in ["ui", "connexion", "restauration", "hors_ligne", "restauration", "deconnexion", "connexion", "revoquee"]:
                etat["panne"] = mode == "hors_ligne"
                if mode == "revoquee":
                    etat["revoquee"] = True
                commande = ["godot", "--resolution", "1152x648", "--max-fps", "60", "--audio-driver", "Dummy",
                            "--path", str(RACINE / "goo-goo-kart"), "-s", "tests/essai_compte_ui.gd"]
                if mode != "ui":
                    commande.insert(1, "--headless")
                resultat = subprocess.run(commande, env=dict(env, GGK_COMPTE_MODE=mode), timeout=100, capture_output=True, text=True)
                print(mode, resultat.stdout, resultat.stderr, sep="\n", end="")
                assert resultat.returncode == 0 and "ERROR:" not in resultat.stderr, mode
                assert "COMPTE UI OK" in resultat.stdout, mode
            assert ("/api/interdit", False) not in appels
            assert ("/api/classement", False) in appels and ("/api/classement", True) in appels
            assert ("/api/compte/moi", True) in appels
            print("HTTP local : classement public, Bearer, restauration et révocation vérifiés ; aucune redirection suivie.")
            serveur.shutdown()
            fil.join()


if __name__ == "__main__":
    essayer()
