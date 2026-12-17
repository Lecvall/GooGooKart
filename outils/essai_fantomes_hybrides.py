"""Matrice hybride et exports Godot dans des copies et profils isolés."""

import argparse
import hashlib
import json
import os
import re
import shutil
import socket
from itertools import product
from pathlib import Path

from essai_quatuor_medailles import MEDAILLES, PISTES, RACINE, executer

CCS = (300, 500, 1000)
DOSSIER_TRACES = Path("bots/trajectoires")
CAS = ("matrice", "replis", "reseau", "revue", "exports")
GRAND_TIRAGE = "aleatoire"


def commande(godot, projet):
    return ["nice", "-n", "15", godot, "--headless", "--audio-driver", "Dummy",
            "--path", str(projet)]


def ecrire_manifeste(projet, sortie):
    fichiers = [
        "bots/diamant.gd",
        "bots/or.gd",
        "bots/temps_medailles.gd",
        "bots/trajectoire.gd",
        "bots/trajectoires/provenance.json",
        "bots/trajectoires/temps_1000cc.json",
        "karts/kart.gd",
        "modes/course/aleatoire/aleatoire.tscn",
        "modes/course/course.gd",
        "partie/partie.gd",
    ]
    chemins = [projet / fich for fich in fichiers]
    chemins.extend(sorted((projet / DOSSIER_TRACES).glob("*.res")))
    for dossier in ("tas", "diamant_tas", "diamant_guides", "diamant_guides_humains"):
        chemins.extend(sorted((projet / "bots" / dossier).glob("aleatoire*.res")))
    chemins.extend(sorted((projet / "tests").glob("essai_fantomes_hybrides*.gd")))
    with (sortie / "empreintes.sha256").open("w") as manifeste:
        for chemin in chemins:
            if chemin.is_file():
                empreinte = hashlib.sha256(chemin.read_bytes()).hexdigest()
                manifeste.write(f"{empreinte}  {chemin.relative_to(projet).as_posix()}\n")


def inspecter_journal(code, journal):
    erreurs = [
        ligne.strip() for ligne in journal.splitlines()
        if re.search(r"(?:SCRIPT |PARSE )?ERROR:", ligne)
    ]
    if code:
        erreurs.append(f"Code de sortie {code}")
    return erreurs


def bilan_marqueur(nom, code, journal, marqueur):
    erreurs = inspecter_journal(code, journal)
    ligne = next((ligne for ligne in journal.splitlines() if ligne.startswith(marqueur)), "")
    fermeture = []
    if not ligne:
        erreurs.append(f"Bilan absent ({marqueur.strip()})")
    elif not code:
        fermeture = [erreur for erreur in erreurs if "resources still in use at exit" in erreur]
        erreurs = [erreur for erreur in erreurs if erreur not in fermeture]
    donnees = json.loads(ligne[len(marqueur):]) if ligne else {}
    if isinstance(donnees.get("erreurs"), int) and donnees["erreurs"] > 0:
        erreurs.append(f"{donnees['erreurs']} contrôles Godot en échec")
    print(nom, erreurs or ("OK avec avertissement de fermeture" if fermeture else "OK"), flush=True)
    return {"cas": nom, **donnees, "erreurs": erreurs, "avertissements_fermeture": fermeture}


def importer(godot, projet, sortie, profil):
    args = commande(godot, projet) + ["--editor", "--import", "--quit"]
    code, journal = executer(args, profil, 240)
    if not code and "Cannot open file 'res://.godot/imported/" in journal:
        # Le thème est demandé une première fois avant l'import des polices.
        (sortie / "import-bootstrap.log").write_text(journal)
        code, journal = executer(args, profil, 240)
    (sortie / "import.log").write_text(journal)
    return inspecter_journal(code, journal)


def lancer(godot, projet, sortie, profil, piste, cc, nom, repli="", options=()):
    args = ["--fixed-fps", "10", "-s", "tests/essai_fantomes_hybrides.gd", "--",
            "--solo", "--mode", "course", "--piste", f"res://modes/course/{piste}/{piste}.tscn",
            "--cylindree", str(cc), "--fantomes", "--speedrun", "--bots", "0",
            "--balade", "0", "--joueurs-min", "1", *options]
    ancien = os.environ.get("GGK_HYBRIDE_REPLI")
    os.environ["GGK_HYBRIDE_REPLI"] = repli
    try:
        code, journal = executer(commande(godot, projet) + args, profil / nom, 240)
    finally:
        if ancien is None:
            os.environ.pop("GGK_HYBRIDE_REPLI", None)
        else:
            os.environ["GGK_HYBRIDE_REPLI"] = ancien
    chemin = sortie / f"{nom}.log"
    chemin.write_text(journal)
    bilan = {"cas": nom, "piste": piste, "cc": cc}
    lignes = [ligne[8:] for ligne in journal.splitlines() if ligne.startswith("HYBRIDE ")]
    if lignes:
        bilan.update(json.loads(lignes[-1]))
    else:
        bilan["erreurs"] = ["Bilan Godot absent"]
    bilan["erreurs"].extend(inspecter_journal(code, journal))
    print(nom, "OK" if not bilan["erreurs"] else bilan["erreurs"], flush=True)
    return bilan


def matrice(args, projet, sortie, profil):
    return [lancer(args.godot, projet, sortie, profil, piste, cc, f"{piste}-{cc}")
            for piste, cc in product(args.pistes, args.cc)]


def replis(args, projet, sortie, profil):
    piste = GRAND_TIRAGE if args.pistes == [GRAND_TIRAGE] else "hmigo"
    cc, medaille = 1000, "or"
    traces = projet / DOSSIER_TRACES
    cible = traces / f"{piste}_{cc}_{medaille}.res"
    voisine = traces / f"{piste}_{cc}_argent.res"
    masquees = projet / "bots/.trajectoires-banc"
    if traces.exists():
        traces.rename(masquees)
    try:
        bilans = [lancer(args.godot, projet, sortie, profil, piste, cc, "catalogue-absent",
                         "catalogue-absent")]
    finally:
        if masquees.exists():
            masquees.rename(traces)
    if not cible.is_file() or not voisine.is_file():
        return bilans + [{"cas": "replis", "erreurs": ["Références nécessaires pour isoler chaque repli"]}]
    intact = cible.read_bytes()
    try:
        cible.unlink()
        bilans.append(lancer(args.godot, projet, sortie, profil, piste, cc, "absente", medaille))
        shutil.copyfile(voisine, cible)
        bilans.append(lancer(args.godot, projet, sortie, profil, piste, cc, "identite-incompatible", medaille))
    finally:
        cible.write_bytes(intact)
    bilans.append(lancer(args.godot, projet, sortie, profil, piste, cc, "tours-incompatibles",
                         "tours", ("--tours", "1")))
    bilans.append(lancer(args.godot, projet, sortie, profil, piste, cc, "temoin-force",
                         "force", ("--fantomes-physiques",)))
    return bilans


def reseau(args, projet, sortie, profil):
    bilans = []
    for piste, speedrun in product(args.pistes, (False, True)):
        nom = f"reseau-{piste}-{'speedrun' if speedrun else 'course'}"
        with socket.socket() as reserve:
            reserve.bind(("127.0.0.1", 0))
            port = reserve.getsockname()[1]
        # Le client vient réellement du réseau ; l'authentification est couverte
        # séparément par le banc API et par celui du déblocage Or.
        os.environ.update(GGK_PORT_TEST=str(port), GGK_TICKET="", GGK_SECRET_TEST="")
        options = ["--speedrun", "--bots", "0", "--joueurs-max", "1"] if speedrun else [
            "--bots", "1", "--joueurs-max", "2"]
        args_jeu = ["--mode", "course", "--piste", f"res://modes/course/{piste}/{piste}.tscn",
                    "--cylindree", "1000", "--fantomes", "--balade", "0", "--joueurs-min", "2", *options]
        code, journal = executer(commande(args.godot, projet) + ["--max-fps", "90", "-s",
                                  "tests/essai_fantomes_hybrides_reseau.gd", "--", *args_jeu],
                                  profil / nom, 40)
        (sortie / f"{nom}.log").write_text(journal)
        bilans.append(bilan_marqueur(nom, code, journal, "HYBRIDE RÉSEAU OK "))
    return bilans


def revue(args, projet, sortie, profil):
    bilans = []
    for piste in args.pistes:
        nom = f"revue-{piste}"
        code, journal = executer(commande(args.godot, projet) + ["--fixed-fps", "10", "-s",
                                  "tests/essai_fantomes_hybrides_revue.gd", "--", piste],
                                  profil / nom, 100)
        (sortie / f"{nom}.log").write_text(journal)
        bilans.append(bilan_marqueur(nom, code, journal, "HYBRIDE REVUE OK "))
    return bilans


def guides(args, projet, sortie, profil):
    """Réutiliser le vrai départ et la relance du banc consacré au Grand Tirage."""
    bilans = []
    for cc in args.cc:
        nom = f"guides-aleatoire-{cc}"
        options = ["--solo", "--mode", "course", "--piste", "res://modes/course/aleatoire/aleatoire.tscn",
                   "--cylindree", str(cc), "--speedrun", "--bots", "0", "--balade", "0",
                   "--fantomes-physiques", "--guides-requis"]
        code, journal = executer(commande(args.godot, projet) + ["--fixed-fps", "10",
                                  "-s", "tests/essai_aleatoire_karts.gd", "--", *options],
                                  profil / nom, 180)
        (sortie / f"{nom}.log").write_text(journal)
        bilans.append(bilan_marqueur(nom, code, journal, "GRAND TIRAGE KARTS "))
    return bilans


def ressources_attendues(pistes, chemins, sans_traces):
    pistes_catalogue = [piste for piste in PISTES if piste != "googoo"]
    if GRAND_TIRAGE in pistes or any(Path(chemin).name.startswith("aleatoire_") for chemin in chemins):
        pistes_catalogue.append(GRAND_TIRAGE)
    if sans_traces:
        return []
    return sorted((DOSSIER_TRACES / f"{piste}_{cc}_{medaille}.res").as_posix()
                  for piste, cc, medaille in product(pistes_catalogue, CCS, MEDAILLES))


def exports(args, projet, sortie, profil):
    destination = sortie / "exports"
    destination.mkdir()
    local = profil / "data/godot"
    local.mkdir(parents=True)
    local.joinpath("export_templates").symlink_to(args.templates.resolve(), target_is_directory=True)
    chemins = sorted(p.relative_to(projet).as_posix() for p in (projet / DOSSIER_TRACES).glob("*.res"))
    attendus = ressources_attendues(args.pistes, chemins, args.sans_traces)
    manquants = sorted(set(attendus) - set(chemins))
    inattendus = sorted(set(chemins) - set(attendus))
    bilans = []
    for preset, nom in (("Serveur Linux", "serveur.arm64"), ("Web", "index.html"),
                        ("Client Linux", "client.x86_64")):
        code, journal = executer(commande(args.godot, projet) + [
            "--export-release", preset, str(destination / nom)], profil, 240)
        (sortie / f"export-{nom}.log").write_text(journal)
        erreurs = inspecter_journal(code, journal)
        pck = (destination / nom).with_suffix(".pck")
        taille = pck.stat().st_size if pck.is_file() else 0
        if not (destination / nom).is_file() or not taille:
            erreurs.append("Export ou pack absent")
        contenu = pck.read_bytes() if taille else b""
        incluses = [chemin for chemin in chemins if chemin.encode() in contenu]
        nombre_attendu = 0 if preset == "Web" else len(chemins)
        if len(incluses) != nombre_attendu:
            erreurs.append(f"Trajectoires dans le pack principal : {len(incluses)} au lieu de {nombre_attendu}")
        if manquants or inattendus:
            erreurs.append(f"Références attendues : {len(attendus)}, présentes : {len(chemins)}")
        bilan = {"cas": preset, "pack_octets": taille, "trajectoires_incluses": len(incluses),
                 "trajectoires_octets": sum((projet / chemin).stat().st_size for chemin in chemins),
                 "references_manquantes": manquants, "references_inattendues": inattendus, "erreurs": erreurs}
        print(json.dumps(bilan, ensure_ascii=False), flush=True)
        bilans.append(bilan)
    return bilans


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--lot", choices=(*CAS, "guides"), nargs="+", default=CAS)
    parser.add_argument("--projet", type=Path, default=RACINE / "goo-goo-kart")
    parser.add_argument("--sortie", type=Path, required=True)
    parser.add_argument("--pistes", choices=(*PISTES, GRAND_TIRAGE), nargs="+", default=PISTES)
    parser.add_argument("--cc", choices=CCS, type=int, nargs="+", default=CCS)
    parser.add_argument("--godot", default="godot")
    parser.add_argument("--templates", type=Path, default=Path(os.environ.get(
        "XDG_DATA_HOME", Path.home() / ".local/share")) / "godot/export_templates")
    parser.add_argument("--sans-traces", action="store_true", help="Export témoin sans catalogue")
    args = parser.parse_args()
    sortie = args.sortie.resolve()
    source = args.projet.resolve()
    if sortie.is_relative_to(source):
        parser.error("--sortie doit être hors du projet")
    sortie.mkdir(parents=True)
    projet = sortie / "projet"
    shutil.copytree(source, projet, ignore=shutil.ignore_patterns(".godot"))
    if args.sans_traces:
        shutil.rmtree(projet / DOSSIER_TRACES, ignore_errors=True)
    ecrire_manifeste(projet, sortie)
    profil = sortie / "profil"
    erreurs = importer(args.godot, projet, sortie, profil / "import")
    if erreurs:
        print(erreurs, flush=True)
        return 2
    bilans = []
    lots = {"matrice": matrice, "replis": replis, "reseau": reseau, "revue": revue, "exports": exports, "guides": guides}
    for lot in args.lot:
        bilans.extend(lots[lot](args, projet, sortie, profil))
        (sortie / "bilans.json").write_text(json.dumps(bilans, ensure_ascii=False, indent=2) + "\n")
    return int(any(bilan["erreurs"] for bilan in bilans))


if __name__ == "__main__":
    raise SystemExit(main())
