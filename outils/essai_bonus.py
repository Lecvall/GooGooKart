"""Scénarios WebSocket. Avec --captures, un client rend chaque effet sous Xvfb."""
import argparse
import re
import time
from pathlib import Path
from essai_reseau import attendre, instances

CAS = {
    "knacki": (0, "Knacki froide", ["Roquette créée", "Explosion de la Knacki"]),
    "boost": (0, "Eau gazeuse à prouts", ["Effet boost sur A", "PV B 0"]),
    "popups": (0, "Salve de pop-ups", ["Effet popups sur B"]),
    "bouclier": (0, "Bouclier", ["Effet bouclier sur A", "Fin du bouclier"]),
    "mine": (0, "Mine glitch", ["Effet mine sur A", "Effet ecran_pixelise sur B", "PV B 65"]),
    "fraises": (0, "Confiture de fraises", ["Effet pot_fraises", "Effet elastique sur B"]),
    "fraises_zone": (0, "Confiture de fraises", ["Effet pot_fraises", "Effet elastique sur B", "Effet elastique sur C"]),
    "pommes": (0, "Confiture de pommes", ["Effet pot_pommes", "Effet evanoui sur B"]),
    "crane": (0, "Crâne FAAAH", ["Effet faaah sur A", "Atterrissage FAAAH", "PV B 50"]),
    "lawin": (0, "Sauce Lawin", ["Effet lawin sur A", "PV B 88", "Effet brulure sur B"]),
    "caca": (0, "Caca boudin", ["Effet mortier sur A", "Effet caca sur terrain", "Caca boudin écrasé", "PV B 0"]),
    "manette": (0, "", ["Effet flaque sur A"]),
    "flaque": (0, "", ["Effet flaque sur A", "Effet commandes_folles sur B"]),
    "aleatoire": (1, "", ["Tirage annoncé", "Pouvoir activé"]),
    "bras": (2, "", ["Effet bras sur A", "Effet paralyse sur B", "PV B 65"]),
    "missile": (3, "", ["Effet missile sur B", "Effet ordres_remy sur B", "Ordre "]),
    "missile_arriere": (3, "", ["Effet missile sur B", "Effet ordres_remy sur B", "Ordre "]),
    "drone": (0, "Drone de combat", ["Effet drone sur ", "Drone transféré sur ", "mitraille"]),
    "margeniol": (4, "", ["Effet frappe sur A", "Effet bouteille sur terrain", "Explosion de bulles d'eau", "PV B 65", "PV C 82"]),
    "margeniol_delai": (4, "", ["Effet frappe sur A"]),
    "carbo": (6, "", ["Effet carbo sur A", "Effet paralyse sur B", "PV B 55"]),
    "vinaigre": (5, "Bouclier", ["Effet sbire", "PV B 78", "Fin du sbire"]),
    "dj_alpinus": (7, "", ["Effet onde", "Effet brouille sur B", "Fin du brouillage sur B"]),
    "aleatoire_vinaigre": (1, "Bouclier", ["Pouvoir activé vinaigre", "Effet sbire"]),
    "aleatoire_dj": (1, "", ["Pouvoir activé dj_alpinus", "Effet brouille sur B", "Fin du brouillage sur B"]),
}
IMAGES = {"knacki":["knacki", "explosion"], "aleatoire":["aleatoire"],
          "boost":["boost"], "popups":["popups"], "bouclier":["bouclier"],
          "mine":["mine","ecran_pixelise"], "flaque":["flaque"], "bras":["bras"],
          "missile":["missile", "ordres_remy"], "drone":["drone"], "margeniol":["vue_aerienne", "bouteille", "bulles"], "carbo":["carbo"], "vinaigre":["vinaigre"],
          "dj_alpinus":["dj_onde", "dj_alpinus"], "fraises":["pot_fraises", "elastique"], "pommes":["evanoui"], "crane":["faaah"],
          "lawin":["lawin", "brulure"], "caca":["mortier", "caca"]}


def essai(cas, captures, distance_photo):
    pilote, arme, traces = CAS[cas]
    nombre = 3 if cas in ("fraises_zone", "drone", "margeniol", "vinaigre", "dj_alpinus", "aleatoire_vinaigre", "aleatoire_dj") else 2
    with instances() as lancer:
        commun = ["--scenario-bonus", cas]
        paires = [lancer("serveur", "--serveur", "--joueurs-min", str(nombre),
                         "--arme", arme or "Knacki froide", *commun)]
        attendre(paires[0][0], "Serveur WebSocket", paires[0][1])
        for i in range(nombre):
            nom = chr(65+i)
            photo = bool(captures and cas in IMAGES and i == (1 if cas in ("mine","missile","popups","dj_alpinus","pommes") else 0))
            options = ["--captures", str(captures)] if photo else []
            if photo and distance_photo:
                options += ["--distance-photo", str(distance_photo)]
            journal, proc = lancer(nom, "--rejoindre", "127.0.0.1", "--pseudo", nom,
                                   "--pilote", str(pilote if i == 0 else (3 if cas == "bouclier" else 5)), *commun, *options,
                                   graphique=photo)
            attendre(journal, "Arrivée " + nom, proc)
            paires.append((journal, proc))
            if photo:
                observateur = journal, proc
        for trace in traces:
            for index, (journal, proc) in enumerate(paires):
                if trace in ("Roquette créée", "Explosion de la Knacki") and index:
                    continue
                if trace.startswith("PV "):
                    if index:
                        _, nom, valeur = trace.split()
                        attendre(journal, f"État {nom} PV={valeur}", proc)
                        continue
                if trace.startswith(("Tirage annoncé", "Pouvoir activé")) and index > 1:
                    continue
                attendre(journal, trace, proc)
        if cas in ("flaque","bras","carbo","missile","missile_arriere","fraises","pommes"):
            attendre(paires[2][0], "Conduite imposée chez B", paires[2][1])
        if cas == "mine":
            for message in ("Mine masquée au loin", "Mine visible de près"):
                attendre(paires[2][0], message, paires[2][1])
        if cas == "fraises":
            attendre(paires[0][0], "B ramené près de A", paires[0][1])
            attendre(paires[0][0], "PV B 45", paires[0][1])
        if cas == "pommes":
            attendre(paires[0][0], "Réveil de B", paires[0][1])
        if cas == "crane":
            # Le saut retombe vraiment, avant le délai de secours de 3 s.
            vol = float(re.search(r"Crâne FAAAH retombé après ([\d.]+) s", paires[0][0].read_text())[1])
            assert 0.8 < vol < 2.5, vol
            print(f"Vol du crâne : {vol:.2f} s", flush=True)
        if cas == "lawin":
            # B prend feu, s'enfuit hors du jet et continue de perdre des PV.
            attendre(paires[0][0], "Fin de la brûlure sur B", paires[0][1])
            lignes = paires[0][0].read_text().splitlines()
            assert not any(t.startswith("PV A ") for t in lignes), lignes
            brulures = [i for i, t in enumerate(lignes) if t == "Brûlure sur B"]
            assert len(brulures) == 3, lignes
            assert all(lignes[i + 1].startswith("PV B ") for i in brulures), lignes
            print(f"B a brûlé {len(brulures)} fois après sa sortie du jet", flush=True)
        if cas == "margeniol":
            attendre(paires[1][0], "Retour à la conduite : true", paires[1][1])
            attendre(paires[0][0], "PV B 0", paires[0][1])
            for journal, proc in paires:
                for _ in range(50):
                    if journal.read_text().count("Explosion de bulles d'eau") == 3:
                        break
                    time.sleep(.1)
                texte = journal.read_text()
                assert texte.count("Effet bouteille sur terrain") == 3, texte
                assert texte.count("Explosion de bulles d'eau") == 3, texte
            assert "Kart immobilisé : true" in paires[1][0].read_text()
            assert "PV A " not in paires[0][0].read_text()
        if cas == "margeniol_delai":
            for journal, proc in paires:
                attendre(journal, "Fin de la frappe aérienne", proc)
                assert "Effet bouteille" not in journal.read_text(), journal.read_text()
        if cas == "caca":
            # Trois boules chargées retombent dans la zone annoncée.
            for journal, proc in paires:
                for _ in range(50):
                    if journal.read_text().count("Caca boudin écrasé") == 3:
                        break
                    time.sleep(0.1)
                assert journal.read_text().count("Caca boudin écrasé") == 3, journal.read_text()
            serveur = paires[0][0].read_text()
            assert serveur.count("PV B ") == 1 and "PV A " not in serveur, serveur
        if cas == "bouclier":
            assert "Coup annulé par le bouclier" in paires[0][0].read_text()
            assert all("Effet ordres_remy sur A" not in j.read_text() for j, _ in paires)
        if cas.startswith("aleatoire"):
            attendre(paires[0][0], "Recharge en cours", paires[0][1])
            for j, _ in paires[:2]:
                lignes = j.read_text().splitlines()
                assert sum(t.startswith("Pouvoir activé ") for t in lignes) == 1
                activation = next(i for i, t in enumerate(lignes) if t.startswith("Pouvoir activé "))
                annonces = [t.split()[-1] for t in lignes[:activation] if t.startswith("Tirage annoncé")]
                assert lignes[activation].split()[-1] == annonces[-1]
        if cas == "vinaigre":
            attendre(paires[0][0], "Rebond du sbire", paires[0][1])
            attendre(paires[0][0], "Coup annulé par le bouclier", paires[0][1])
            fins = [t for t in paires[0][0].read_text().splitlines() if t.startswith("Fin du sbire ")]
            assert len(fins) == 6, fins
            for journal, proc in paires:
                for trace in fins:
                    attendre(journal, trace, proc)
                lignes = journal.read_text().splitlines()
                assert sum(t.startswith("Effet sbire ") for t in lignes) == 4, lignes
                assert sum(t.startswith("Fin du sbire ") for t in lignes) == 4, lignes
                assert all(not t.startswith(("PV A ", "PV C ")) for t in lignes), lignes
                assert all(t.startswith(("État A PV=100 ", "État C PV=100 "))
                           for t in lignes if t.startswith(("État A PV=", "État C PV="))), lignes
        if cas in ("dj_alpinus", "aleatoire_dj") and not captures:
            attendre(paires[2][0], "Touche objet testée pendant le brouillage", paires[2][1])
            lignes = paires[0][0].read_text().splitlines()
            debut = lignes.index("Effet brouille sur B")
            refus = lignes.index("Tir refusé pendant le brouillage")
            fin = lignes.index("Fin du brouillage sur B")
            assert debut < refus < fin, lignes
            assert lignes.count("Tir refusé pendant le brouillage") == 1, lignes
            # L'appui manuel est refusé, puis le serveur déclenche l'objet pendant la danse.
            tir_force = lignes.index("Roquette créée par B")
            assert refus < tir_force < fin, lignes
            assert lignes.count("PV B 80") == 1, lignes
            assert all("Effet brouille sur C" not in j.read_text() for j, _ in paires)
        if captures and cas in IMAGES:
            for type_effet in IMAGES[cas]:
                attendre(observateur[0], "Capture " + type_effet, observateur[1])
        for journal, _ in paires:
            assert "ERROR:" not in journal.read_text(), journal.read_text()
        print(f"{cas} ({nombre} clients) · " + " / ".join(traces), flush=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--cas", choices=CAS)
    parser.add_argument("--captures", type=Path)
    parser.add_argument("--distance-photo", type=float)
    args = parser.parse_args()
    if args.distance_photo is not None and (not args.captures or args.distance_photo <= 0):
        parser.error("--distance-photo doit être positive et utilisée avec --captures")
    if args.captures:
        args.captures = args.captures.resolve()
        args.captures.mkdir(parents=True, exist_ok=True)
    for cas in [args.cas] if args.cas else CAS:
        essai(cas, args.captures, args.distance_photo)
