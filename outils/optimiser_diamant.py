"""Recherche locale du Diamant sur une copie. Le même dossier reprend le dernier lot complet."""
import argparse
from concurrent.futures import ThreadPoolExecutor
import hashlib
import json
from pathlib import Path
import random
import shutil
import time

import essai_quatuor_medailles as banc
import generer_trajectoires as generation

# Une génération fixe rend la suite indépendante du nombre de processus et de leur ordre de fin.
TAILLE = 64
LOT = 4
SCRIPT = Path(__file__).with_suffix(".gd").resolve()


def muter(rng, parent, total):
    # Plages [début, fin[ et couples (indice du réglage, valeur) des deux Vector4.
    # Comme dans les essais h7 et v5, alterner violets, petits turbos et sortie sans saut.
    n = parent["portes"]
    if n < total and rng.random() < .8:
        debut = max(0, n - rng.randrange(10))
    else:
        debut = rng.randrange(total)
    fin = min(total, debut + rng.choice((1, 2, 3, 5, 8, 12, 20)))
    choix = rng.choice([
        [4, round(rng.uniform(.72, 2.1), 3)],
        [6, round(rng.uniform(-2.8, 2.8), 3)],
        [5, rng.choice((1.1, 1.4, 1.8, 3, 8))],
        [2, rng.choice((.1, .6, 2)), 3, rng.randint(1, 3)],
        [2, 2, 3, 3, 4, 1.35, 5, 8, 7, 1.5],
        [0, 2.6, 1, 6, 2, .1, 3, 1, 4, 1.7, 5, 1.4, 7, 1],
        [0, 2.3, 1, 5.5, 2, 2, 3, 2, 4, 1.125, 5, 1.4, 7, 1],
        [4, round(rng.uniform(.8, 1.6), 3), 6, round(rng.uniform(-2, 2), 3)],
    ])
    return parent["plan"] + [[debut, fin, *choix]]


def affiner(rng, parent, total):
    # Préparer le virage ou le turbo quelques portes avant la perte observée.
    if not parent.get("pertes") or parent["faute"] or rng.random() < .25:
        return muter(rng, parent, total)
    cible = rng.choices(range(total), weights=parent["pertes"])[0]
    debut = max(0, cible - rng.choice((0, 1, 1, 2, 3, 5)))
    fin = min(total, cible + rng.choice((1, 1, 2, 3)))
    axe = rng.choice((4, 4, 6, 6, 2, 3, 7))
    if axe in (4, 6):
        # Déplacer la cible du regard ou la corde sans effacer les réglages voisins.
        amplitude, mini, maxi = (.15, .55, 2.4) if axe == 4 else (.8, -4, 4)
        valeur = dict(ecart=round(rng.gauss(0, amplitude), 4), min=mini, max=maxi)
        choix = [axe, valeur]
    elif axe == 7:
        choix = [7, rng.choice((0, 1, 1.5, 3, 4))]
    else:
        choix = [2, rng.choice((.1, .4, .85, 2)), 3, rng.randint(1, 3), 5, rng.choice((1.4, 2, 8))]
    return parent["plan"] + [[debut, fin, *choix]]


def evaluer(cmd, dossier, plans, *options, limite=None):
    restant = limite - time.monotonic() if limite is not None else 180
    if restant <= 0:
        return None
    dossier.mkdir(parents=True, exist_ok=True)
    banc.ecrire_json(dossier / "plans.json", plans)
    code, texte = banc.executer([*cmd, *options, str(dossier)], dossier / "profil", min(180, restant))
    if code == 124 and limite is not None and time.monotonic() >= limite:
        return None
    journal = dossier / "godot.log"
    journal.write_text(texte)
    lignes = [l.removeprefix("DIAMANT ") for l in texte.splitlines() if l.startswith("DIAMANT ")]
    if code or "ERROR:" in texte or not lignes:
        raise RuntimeError(f"Échec de mesure, voir {journal}")
    resultat = json.loads(lignes[-1])
    for b, plan in zip(resultat["bilans"], plans, strict=True):
        b["plan"] = plan
    return resultat


def rang(b):
    # Avant la première réussite, progresser de porte en porte depuis la dernière faute.
    return (0, b["pas"]) if b["pas"] and not b["faute"] else (1, -b["portes"], b["dernier"])


def corriger(rng, parent, horizon):
    passages = [0] + [e[0] for e in parent["partiels"]]
    fin = passages[-1]
    debut = passages[max(0, min(horizon - 3, len(passages) - 2))]
    plan = parent["plan"].copy()
    # Changer aussi les bords d'un geste existant, au pas physique près.
    indices = [i for i, geste in enumerate(plan) if geste[1] > debut]
    if indices and rng.random() < .28:
        i = rng.choice(indices)
        geste = plan.pop(i).copy()
        if rng.random() > .1:
            geste[rng.randrange(2)] += rng.choice((-8, -4, -2, -1, 1, 2, 4, 8))
            if geste[1] > geste[0]:
                plan.insert(i, geste)
        return plan
    for _ in range(rng.choice((1, 1, 1, 2, 3))):
        pas = rng.randrange(debut, max(debut + 1, fin))
        longueur = rng.choice((2, 4, 6, 9, 13, 17, 22, 30))
        geste = rng.randrange(6)
        corde = round(rng.uniform(-5, 6), 3) if geste < 3 else 0
        avance = round(rng.uniform(.55, 1.65), 3) if geste < 3 else 1
        palier = rng.choice((1, 1, 2, 3)) if geste in (0, 1) else 0
        maintien = rng.choice((0, 1, 1)) if geste in (3, 4) else -1
        volant = rng.choice((-1, 1, 1)) if geste in (4, 5) else 0
        plan.append([pas, pas + longueur, corde, avance, palier, maintien, volant])
    return plan


def score(b):
    # Le temps seul décide à l'arrivée. Aux portes, privilégier aussi l'élan
    # (environ 6 pas par seconde de turbo restant) et la charge déjà acquise.
    if not b["pas"] or b["faute"]:
        return rang(b)
    pas, vitesse, turbo, charge, aura = b["partiels"][-1]
    return (0, pas - .22 * vitesse - 6 * turbo - 3.4 * charge - .28 * aura)


def mesurer_troncons(etat):
    # Les sorties de ces tronçons de trois portes ne sont pas forcément raccordables.
    ideaux = etat.setdefault("meilleurs_troncons", {})
    for b in etat["parents"]:
        if not b["pas"] or b["faute"]:
            continue
        debut = 0
        for i, passage in enumerate(b["partiels"], 1):
            if i % 3 == 0 or i == etat["total"]:
                duree = passage[0] - debut
                ideaux[str(i)] = min(ideaux.get(str(i), duree), duree)
                debut = passage[0]


def chercher(args, cmd, etat):
    limite = time.monotonic() + args.budget
    fichier = args.sortie / "recherche.json"
    taille_lot = 12 if args.commandes else LOT
    with ThreadPoolExecutor(max_workers=args.jobs) as pool:
        while time.monotonic() < limite and (args.generations is None or etat["generation"] < args.generations):
            g = etat["generation"]
            rng = random.Random(f"{args.graine}/{g}")
            parents = etat["parents"]
            options = []
            if args.commandes:
                # Fenêtre glissante sur trois portes avec sept générations par avancée.
                horizon = min(etat["total"], 2 + g // 7)
                options = ["--commandes", str(horizon)]
                plans = [b["plan"] for b in parents]
                while len(plans) < 16 * taille_lot:
                    parent = parents[0] if rng.random() < .35 else rng.choice(parents)
                    plans.append(corriger(rng, parent, horizon))
            else:
                variante = affiner if args.affiner else muter
                plans = [variante(rng, parents[0] if rng.random() < .75 else rng.choice(parents), etat["total"])
                         for _ in range(TAILLE)]
            lots = [pool.submit(evaluer, cmd, args.sortie / "lots" / str(i // taille_lot),
                                plans[i:i+taille_lot], *options, limite=limite)
                    for i in range(0, len(plans), taille_lot)]
            resultats = [lot.result() for lot in lots]
            if None in resultats:
                break  # Une génération partielle dépendrait de la vitesse de la machine.
            candidats = [b for lot in resultats for b in lot["bilans"]]
            distincts = {}
            if args.commandes:
                for b in sorted(candidats, key=score if horizon < etat["total"] else rang):
                    distincts.setdefault(tuple(b["partiels"][-1]) if b["partiels"] else (), b)
            else:
                for b in sorted(parents + candidats, key=rang):
                    distincts.setdefault(rang(b), b)
            etat["parents"] = list(distincts.values())[:10 if args.commandes else 5]
            if args.commandes:
                mesurer_troncons(etat)
            etat["generation"] += 1
            banc.ecrire_json(fichier.with_suffix(".tmp"), etat)
            fichier.with_suffix(".tmp").replace(fichier)
            champion = etat["parents"][0]
            print(f"Génération {g + 1}, {champion['portes']} portes, {champion['pas']} pas", flush=True)


def valider(args, copie, cmd, etat):
    cible = copie / "bots/diamant_tas" / f"{args.piste}_{args.cc}.res"
    commande = generation.commande(args.godot, copie, args.piste, args.cc, "tests/essai_quatuor_medailles.gd")
    options = ["--commandes", str(etat["total"])] if args.commandes else []
    finalistes = etat["parents"]
    if args.commandes and finalistes[0]["portes"] < etat["total"]:
        # Le budget peut expirer avant la dernière fenêtre. Compléter alors les
        # préfixes au volant sectoriel et ne comparer que des courses entières.
        plans = [b["plan"] for b in finalistes]
        essais = evaluer(cmd, args.sortie / "complets", plans, *options)
        finalistes = sorted(essais["bilans"], key=rang)
    for numero, meilleur in enumerate(finalistes):
        if not etat.get("faute_initiale") and meilleur["pas"] > etat["reference"]["diamant"]:
            raise RuntimeError("Les finalistes plus rapides ont échoué au contrôle. Conserver la référence.")
        if rang(meilleur)[0] or meilleur["pas"] >= etat["reference"]["or"]:
            raise RuntimeError("Aucun Diamant admissible devant Or. Relancer avec le même dossier.")
        dossier = args.sortie / f"final-{numero}"
        # Repartir du TAS d'origine, y compris si un autre finaliste a échoué.
        shutil.copyfile(args.projet / cible.relative_to(copie), cible)
        essai = evaluer(cmd, dossier, [meilleur["plan"]], "--exporter", "--reference", *options)
        if rang(essai["bilans"][0]) != rang(meilleur):
            continue
        shutil.copyfile(dossier / "diamant.res", cible)
        # Contrôle indépendant jusqu'à l'arrivée de Bronze, sans enregistrement.
        code, texte = banc.executer(commande, dossier / "quatuor", 180)
        (dossier / "quatuor.log").write_text(texte)
        bilan = banc.lire_bilan(texte, code, args.piste, args.cc, "initial", False)
        if bilan["valide"] and {m: t["pas"] for m, t in bilan["chronos"].items()} == essai["arrivees"]:
            break
    else:
        raise RuntimeError("Échec des quatuors de contrôle, voir les journaux final-*")
    if args.piste != "googoo":
        generation.provenance(args.sortie, banc.empreintes(copie), etat["godot"])
        capture = generation.capturer(args.sortie, args.piste, args.cc,
                                       generation.commande(args.godot, copie, args.piste, args.cc))
        if not capture["valide"] or capture["arrivees_pas"] != essai["arrivees"]:
            raise RuntimeError(f"Capture invalide, voir {capture['journal']}")
    verification = [args.godot, "--headless", "--audio-driver", "Dummy", "--path", str(copie),
                    "-s", "tests/verifier_trajectoires.gd"]
    code, texte = banc.executer(verification, dossier / "verification", 90)
    (dossier / "verification.log").write_text(texte)
    if code or "ERROR:" in texte or "VERIFIER_TRAJECTOIRES " not in texte:
        raise RuntimeError(f"Vérification refusée, voir {dossier}/verification.log")
    return essai["arrivees"], dossier.name


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--piste", required=True, choices=(*banc.PISTES, "aleatoire", "empire"))
    p.add_argument("--cc", type=int, choices=(300, 500, 1000), default=1000)
    p.add_argument("--sortie", type=Path, required=True)
    p.add_argument("--projet", type=Path, default=banc.RACINE / "goo-goo-kart")
    p.add_argument("--godot", default="godot")
    p.add_argument("--jobs", type=int, default=generation.JOBS)
    p.add_argument("--budget", type=int, default=120, help="Secondes de recherche, hors préparation et validation")
    p.add_argument("--generations", type=int, help="Plafond cumulé pour reproduire une recherche")
    mode = p.add_mutually_exclusive_group()
    mode.add_argument("--affiner", action="store_true", help="Cibler les secteurs freinés ou sans turbo")
    mode.add_argument("--commandes", action="store_true", help="Optimiser les appuis par fenêtres de quelques pas")
    p.add_argument("--graine", type=int, default=441)
    args = p.parse_args()
    if args.piste == "empire" and args.cc != 1000:
        p.error("Empire Balzamik est homologué à 1000 cc uniquement")
    args.sortie, args.projet = args.sortie.resolve(), args.projet.resolve()
    if args.jobs < 1 or args.budget < 0 or args.sortie.is_relative_to(args.projet):
        p.error("Vérifier --jobs, --budget et le dossier de sortie hors du projet")
    args.sortie.mkdir(parents=True, exist_ok=True)
    copie = args.sortie / "projet"
    fichier = args.sortie / "recherche.json"
    with banc.verrou_mesure():
        debut = time.monotonic()
        signature = hashlib.sha256(json.dumps(banc.empreintes(args.projet)).encode()).hexdigest()
        cle = [args.piste, args.cc, args.graine, signature]
        cmd = generation.commande(args.godot, copie, args.piste, args.cc, SCRIPT)
        if args.commandes:
            cle.append("commandes")
        if args.affiner:
            cmd.append("--affiner")
            cle.append("affiner")
        if fichier.exists():
            etat = json.loads(fichier.read_text())
            if etat["cle"] != cle:
                p.error("Source, piste, cylindrée ou graine différente, choisir une autre sortie")
            code, version = banc.executer([args.godot, "--headless", "--audio-driver", "Dummy", "--version"],
                                           args.sortie / "profils/version", 30)
            if code or version.strip() != etat["godot"]:
                p.error("La reprise exige la même version de Godot")
            relatif = f"bots/diamant_tas/{args.piste}_{args.cc}.res"
            shutil.copyfile(args.projet / relatif, copie / relatif)
        else:
            _, version = generation.preparer(args.godot, args.projet, args.sortie)
            options = ["--commandes", "0"] if args.commandes else []
            base = evaluer(cmd, args.sortie / "reference", [[]], "--reference", *options)
            etat = dict(cle=cle, godot=version, total=base["total"], reference=base["arrivees"],
                        faute_initiale=base["bilans"][0]["faute"], parents=base["bilans"], generation=0)
            banc.ecrire_json(fichier, etat)
        print("Référence", etat["reference"], flush=True)
        chercher(args, cmd, etat)
        nouveau, dossier = valider(args, copie, cmd, etat)
        bilan = dict(reference=etat["reference"], faute_initiale=etat.get("faute_initiale"), nouveau=nouveau,
                     validation=dossier, generations=etat["generation"], duree_s=round(time.monotonic() - debut, 2))
        if str(etat["total"]) in etat.get("meilleurs_troncons", {}):
            bilan["ideal_pas"] = sum(etat["meilleurs_troncons"].values())
        banc.ecrire_json(args.sortie / "bilan.json", bilan)
        print(bilan)


if __name__ == "__main__":
    main()
