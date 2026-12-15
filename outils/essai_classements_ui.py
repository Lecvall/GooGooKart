"""Vrai rendu Godot et clics du classement, avec réponses HTTP locales sans records.

python3 outils/essai_classements_ui.py --captures captures/classements-ui/apres
Ajouter --avant avant la correction pour documenter les chevauchements.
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
from urllib.parse import parse_qs, urlparse

RACINE = Path(__file__).resolve().parents[1]
LONG = "WWWWWWWWWWWWWWWWWWWWWWWW"


def essayer():
    arguments = argparse.ArgumentParser(description=__doc__)
    arguments.add_argument("--captures", type=Path)
    arguments.add_argument("--avant", action="store_true")
    args = arguments.parse_args()
    creations = []

    class Annuaire(BaseHTTPRequestHandler):
        def log_message(self, *_):
            pass

        def repondre(self, donnees, statut=200):
            contenu = json.dumps(donnees).encode()
            self.send_response(statut)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(contenu)))
            self.end_headers()
            self.wfile.write(contenu)

        def do_GET(self):
            url = urlparse(self.path)
            assert "pseudo" not in parse_qs(url.query)
            pseudo = self.headers.get("Authorization", "").removeprefix("Bearer ")
            if url.path == "/api/or":
                if pseudo == "Indisponible":
                    self.repondre({}, 503)
                else:
                    n = 5 if pseudo == LONG else (0 if pseudo == "Sans bot" else 2)
                    self.repondre(dict(circuits=list(range(n)), total=5, debloque=n == 5))
            elif url.path == "/api/classement":
                if pseudo == "Indisponible":
                    self.repondre({}, 503)
                else:
                    top = [dict(rang=i + 1, pseudo=pseudo if i == 2 else LONG + str(i),
                                pilote="dj_alpinus", temps=104456 + i * 123,
                                meilleur=34098 + i * 123, date="2026-12-15") for i in range(10)]
                    self.repondre(dict(top=[] if pseudo == "Sans bot" else top,
                                       personnel=top[2] if pseudo != "Sans bot" else None))
            elif url.path == "/api/salons":
                self.repondre([dict(adresse="ws://127.0.0.1:19999", etat="attente",
                                    speedrun=True, piste_id="googoo")])
            else:
                self.repondre({}, 404)

        def do_POST(self):
            donnees = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
            if self.path == "/api/compte/connexion":
                self.repondre(dict(pseudo=donnees["pseudo"], jeton=donnees["pseudo"], expiration=int(time.time()) + 90 * 86400))
                return
            if self.path == "/api/compte/deconnexion":
                self.repondre({})
                return
            creations.append(donnees)
            self.repondre(dict(adresse="ws://127.0.0.1:19999"), 201)

    with tempfile.TemporaryDirectory(prefix="ggk-classements-") as temporaire:
        with ThreadingHTTPServer(("127.0.0.1", 0), Annuaire) as serveur:
            fil = threading.Thread(target=serveur.serve_forever, daemon=True)
            fil.start()
            env = dict(os.environ, XDG_DATA_HOME=temporaire,
                       GGK_UI_URL=f"http://127.0.0.1:{serveur.server_port}/api/salons",
                       GGK_UI_AVANT="1" if args.avant else "")
            if args.captures:
                args.captures.mkdir(parents=True, exist_ok=True)
                env["GGK_UI_CAPTURES"] = str(args.captures.resolve())
            commande = ["godot", "--resolution", "1152x648", "--max-fps", "60",
                        "--audio-driver", "Dummy", "--path", str(RACINE / "goo-goo-kart"),
                        "-s", "tests/essai_classements_ui.gd", "--", "--mode", "course",
                        "--piste", "res://modes/course/googoo/googoo.tscn", "--bots", "0"]
            resultat = subprocess.run(commande, env=env, timeout=180, capture_output=True, text=True)
            print(resultat.stdout, end="")
            print(resultat.stderr, end="")
            serveur.shutdown()
            fil.join()
            assert resultat.returncode == 0 and "ERROR:" not in resultat.stderr
            assert "CLASSEMENTS UI OK" in resultat.stdout
            if not args.avant:
                assert len(creations) == 1, creations
                assert creations[0]["speedrun"] and creations[0]["bots"] == 0
                assert creations[0]["fantomes"] and creations[0]["max"] == 1 and creations[0]["piste"] == "googoo"
                assert creations[0]["cylindree"] == 500
            print("HTTP local : aucun accès aux records" + ("." if args.avant else " ; création rapide vérifiée."))


if __name__ == "__main__":
    essayer()
