"""Observe deux minutes de bataille puis remplace un bot par un second client."""
import json
import os
import re
import tempfile
import time
from pathlib import Path
from essai_reseau import attendre, arreter, instances


def essai():
    adresse = "127.0.0.1"
    with tempfile.TemporaryDirectory() as dossier, instances() as lancer:
        fichier = Path(dossier) / "statut.json"
        journal, serveur = lancer("serveur", "--serveur", "--bots", "7", "--statut", str(fichier))
        attendre(journal, "karts=7", serveur)
        client, humain = lancer("client", "--rejoindre", adresse, "--pseudo", "Temoin")
        attendre(client, "Arrivée Temoin, karts=8", humain)
        time.sleep(120)
        statut = json.loads(fichier.read_text())
        assert (statut["joueurs"], statut["bots"]) == (1, 7), statut
        traces = journal.read_text()
        for motif in [r"^Cube\d+ ramassé", r"^Roquette créée par Bot ", r"^Pouvoir activé ",
                      r"^Bot .+ a .+", r"^Dégagé -\d+"]:
            nombre = len(re.findall(motif, traces, re.MULTILINE))
            print(motif, nombre, flush=True)
            assert nombre > 0, motif
        second, renfort = lancer("renfort", "--rejoindre", adresse, "--pseudo", "Renfort")
        attendre(second, "Arrivée Renfort, karts=8", renfort)
        attendre(client, "Départ Bot ", humain)
        time.sleep(2.2)
        statut = json.loads(fichier.read_text())
        assert (statut["joueurs"], statut["bots"]) == (2, 6), statut
        arreter(renfort)
        attendre(client, "Départ Renfort", humain)
        time.sleep(2.2)
        statut = json.loads(fichier.read_text())
        assert (statut["joueurs"], statut["bots"]) == (1, 7), statut
        for sortie in [journal, client, second]:
            assert "ERROR:" not in sortie.read_text(), sortie.read_text()[-2000:]
        print("Le renfort remplace un bot, puis libère sa place.")


if __name__ == "__main__":
    os.environ.setdefault("GOOGOO_PORT", "19192")
    essai()
