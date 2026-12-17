"""Contrat jeu réel HTTP/WebSocket, avec base, comptes et profils jetables."""
import os
from pathlib import Path
import socket
import subprocess
import sys
import tempfile
import threading
import time

from compte_essai import compte, demander, ticket

racine = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(racine))


def essai():
    with tempfile.TemporaryDirectory() as dossier:
        os.environ["RUNTIME_DIRECTORY"] = dossier
        from salons import lobby

        lobby.BASE = Path(dossier) / "speedrun.sqlite3"
        lobby.initialiser()
        class API(lobby.API):
            def post(self):
                if self.path == "/essai/expirer":
                    # Horloge de session simulée uniquement dans cette base jetable.
                    with lobby.comptes.connexion(lobby.BASE, ecriture=True) as db:
                        db.execute("UPDATE sessions SET expiration=0 WHERE empreinte=?",
                                   (lobby.comptes.empreinte(perime),))
                    return self.repondre(200, {})
                if self.path == "/interne/identite":
                    time.sleep(.1)  # Permet une déconnexion pendant l'échange réel.
                return super().post()

        with lobby.ThreadingHTTPServer(("127.0.0.1", 0), API) as serveur:
            threading.Thread(target=serveur.serve_forever, daemon=True).start()
            session = compte(serveur.server_port, "Camille")
            # Débloquer par le même contrat privé que la simulation serveur.
            consomme = ticket(serveur.server_port, session)
            identite = demander(serveur.server_port, "/interne/identite", {"ticket": consomme}, lobby.JETON)
            for piste in lobby.PISTES:
                demander(serveur.server_port, "/interne/speedrun",
                         {"victoire_or": True, "piste": piste, "cylindree": 1000,
                          "preuve": identite["preuve"]}, lobby.JETON)
            for piste in lobby.CIRCUITS_DEFI[:3]:
                demander(serveur.server_port, "/interne/speedrun",
                         {"victoires": ["argent"], "piste": piste, "cylindree": 1000,
                          "preuve": identite["preuve"]}, lobby.JETON)
            for piste in lobby.CIRCUITS_DEFI:
                if piste != "googoo":
                    demander(serveur.server_port, "/interne/speedrun",
                             {"victoires": ["bronze", "diamant"], "piste": piste, "cylindree": 1000,
                              "preuve": identite["preuve"]}, lobby.JETON)
            for mode in ("speedrun", "or"):
                if mode == "speedrun":
                    perime = compte(serveur.server_port, "Périmé")
                else:
                    perime = demander(serveur.server_port, "/api/compte/connexion",
                                      {"pseudo": "Périmé", "mot_de_passe": "Essai local uniquement 2026"})["jeton"]
                with socket.socket() as reserve:
                    reserve.bind(("127.0.0.1", 0))
                    port = reserve.getsockname()[1]
                env = dict(os.environ, GOOGOO_PORT_ANNUAIRE=str(serveur.server_port),
                           GOOGOO_SPEEDRUN=lobby.JETON, XDG_DATA_HOME=dossier,
                           GGK_PORT_TEST=str(port), GGK_TICKET=ticket(serveur.server_port, session),
                           GGK_TICKET_CONSOMME=consomme, GGK_SESSION=session,
                           GGK_TICKET_EXPIRE=ticket(serveur.server_port, perime), GGK_SESSION_EXPIRE=perime)
                commande = ["godot", "--headless", "--max-fps", "60", "--audio-driver", "Dummy",
                            "--path", str(racine / "goo-goo-kart"), "-s", "tests/essai_compte_reseau.gd", "--",
                            "--mode", "course", "--piste", lobby.PISTES["googoo"][1],
                            "--cylindree", "1000", "--bots", "0", "--fantomes", "--balade", "0"]
                if mode == "speedrun":
                    commande.append("--speedrun")
                resultat = subprocess.run(commande, env=env, timeout=45, capture_output=True, text=True)
                sortie = resultat.stdout + resultat.stderr
                print(sortie, flush=True)
                assert resultat.returncode == 0 and "ERROR:" not in sortie
                assert "Comptes réseau :" in sortie
                assert identite["preuve"] not in sortie and env["GGK_TICKET"] not in sortie
                classement = demander(serveur.server_port, "/api/classement?piste=googoo&cylindree=1000&pseudo=Usurpation")
                assert classement["personnel"] is None
                assert [e["pseudo"] for e in classement["top"]] == ["Camille"]
            serveur.shutdown()
        print("OK : HTTP et WebSocket réels, invité et connecté, Speedrun et Bot or")


if __name__ == "__main__":
    essai()
