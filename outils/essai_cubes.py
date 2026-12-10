"""Vérifie le ramassage et le retour des cubes avec deux clients Godot."""
import time

from essai_reseau import attendre, instances, positions


def essai():
    with instances() as lancer:
        serveur, processus = lancer("serveur", "--serveur", "--arme", "Knacki froide")
        attendre(serveur, "Serveur WebSocket", processus)
        a, premier = lancer("A", "--rejoindre", "127.0.0.1", "--pseudo", "A",
                            "--auto-avance", "--tir-auto", "--essai-cubes")
        refus = "Tir refusé pour A (aucune arme)"
        attendre(serveur, refus, processus)
        print(refus)
        b, second = lancer("B", "--rejoindre", "127.0.0.1", "--pseudo", "B")
        attendre(b, "karts=2", second)

        attendre(serveur, "Cube5 ramassé", processus)
        ramassage = time.monotonic()
        etat = "État A PV=100 éliminations=0 morts=0 arme="
        for journal, pair in ((a, premier), (b, second)):
            attendre(journal, "Cube5 ramassé", pair)
            attendre(journal, etat + "Knacki froide", pair)
        print("Cube5 ramassé et Knacki froide répliquée chez A et B")

        tir = "Roquette créée par A"
        attendre(serveur, tir, processus)
        traces = serveur.read_text()
        assert traces.index(refus) < traces.index("Cube5 ramassé") < traces.index(tir)
        assert traces.count(tir) == 1, traces

        texte = "Cube5 disponible"
        attendre(serveur, texte, processus)
        delai = time.monotonic() - ramassage
        assert 9.7 < delai < 10.4, delai
        for journal, pair in ((a, premier), (b, second)):
            attendre(journal, texte, pair)
            traces = journal.read_text()
            assert "Cube2 ramassé" not in traces and "ERROR:" not in traces, traces
            assert etat + "aucune" in traces.split(etat + "Knacki froide", 1)[1], traces
        traces = serveur.read_text()
        assert any(z < -15 for _, _, _, z in positions(serveur)), traces
        assert "Cube2 ramassé" not in traces and "ERROR:" not in traces, traces
        print("A traverse Cube2 en le laissant disponible, puis son tir consomme la Knacki")
        print(f"Cube5 réapparu chez A et B après {delai:.2f} s")


if __name__ == "__main__":
    essai()
