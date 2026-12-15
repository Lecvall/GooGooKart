"""Départs Course avec plusieurs clients WebSocket dans un même processus Godot."""
import subprocess

from essai_reseau import PROJET, attendre, instances


def essai(piste, cc, total, balade, bots):
    """Les premiers joueurs rejoignent la balade, les suivants le décompte sur la grille."""
    attendu = cc if cc in (300, 500, 1000) else 300
    choix = f"{cc}cc" if cc is not None else "par défaut"
    print(f"{piste} {choix} → {attendu}cc · {total} humains dont {balade} en balade · {bots} bots au départ du salon")
    with instances() as lancer:
        options = ["--cylindree", str(cc)] if cc is not None else []
        journal, serveur = lancer("serveur", "--serveur", "--mode", "course", *options,
                                  "--piste", f"res://modes/course/{piste}/{piste}.tscn",
                                  "--balade", "1" if balade else "0", "--attendre-humain",
                                  "--bots", str(bots), "--joueurs-max", str(total),
                                  "--joueurs-min", str(min(2, total)))
        attendre(journal, "Serveur WebSocket", serveur)
        clients = subprocess.run(["godot", "--headless", "--path", PROJET, "--script", "res://tests/clients_course.gd",
                                  "--", str(total), str(balade), str(attendu)], timeout=35, text=True,
                                 stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        attendre(journal, f"Partie en_cours joueurs={total}", serveur)
        # À la déconnexion des clients de test, le salon recrée les bots.
        # Limiter le contrôle du journal à la course mesurée, avant ce démontage.
        traces = journal.read_text().partition("Départ J1,")[0]
        assert clients.returncode == 0 and "ERROR:" not in clients.stdout, clients.stdout
        assert "ERROR:" not in traces and f"Course {attendu}cc" in traces, traces
        if bots:
            assert traces.split("Partie en_cours")[0].count("Départ Bot ") == bots, traces
        for ligne in clients.stdout.splitlines():
            if ligne.startswith(("Inscription ", "J")):
                print(ligne)


if __name__ == "__main__":
    essai("hmigo", 1000, total=3, balade=0, bots=0)
    essai("voie_lardon", 300, total=3, balade=3, bots=0)
    essai("googoo", 300, total=4, balade=3, bots=3)
    essai("hmigo", 500, total=4, balade=4, bots=0)
    essai("voie_lardon", None, total=2, balade=0, bots=0)
    essai("voie_lardon", 150, total=2, balade=0, bots=0)
