"""Valeurs CLI, défauts et migration de cylindrée sur un vrai serveur Godot."""
import json
import os
from pathlib import Path
import socket
import subprocess
from tempfile import TemporaryDirectory

PROJET = Path(__file__).resolve().parents[1] / "goo-goo-kart"


def essai():
    with TemporaryDirectory() as dossier:
        statut = Path(dossier) / "statut.json"
        with socket.socket() as reserve:
            reserve.bind(("127.0.0.1", 0))
            port = reserve.getsockname()[1]
        env = dict(os.environ, XDG_DATA_HOME=dossier, GOOGOO_PORT=str(port))
        for speedrun in (False, True):
            for valeur in (None, "300", "500", "1000", "50", "100", "150", "200", "250", "invalide"):
                attendu = int(valeur) if valeur in ("300", "500", "1000") else 300
                statut.unlink(missing_ok=True)
                arguments = ["--cylindree", valeur] if valeur is not None else []
                resultat = subprocess.run(
                    ["godot", "--headless", "--audio-driver", "Dummy", "--path", str(PROJET),
                     "-s", "tests/essai_reglages_cylindree.gd", "--", "--cli", "--mode", "course", "--journal",
                     "--piste", "res://modes/course/piste_test.tscn", "--statut", str(statut),
                     *arguments, *(["--speedrun"] if speedrun else [])],
                    env=env, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=30)
                assert resultat.returncode == 0 and "ERROR:" not in resultat.stdout, resultat.stdout
                assert f"Course {attendu}cc" in resultat.stdout, resultat.stdout
                donnees = json.loads(statut.read_text())
                assert donnees["mode"] == "Course" and donnees["cylindree"] == attendu, donnees
                print(f"{'Speedrun' if speedrun else 'Course'} CLI {valeur or 'par défaut'} → {attendu}cc")


if __name__ == "__main__":
    essai()
