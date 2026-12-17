"""Manifeste commun à la construction GitHub et à l’installateur du Pi."""
import hashlib
import json
from pathlib import Path, PurePosixPath
import re
import shutil
import stat
import sys
import zipfile


FICHIERS_JEU = frozenset({"goo.pck", "lobby.py", "comptes.py", "comptes_admin.py", "COMPTES.md"})
FICHIERS_REQUIS = FICHIERS_JEU | {"web/index.html", "web/GooGooKart-PC.pck"}
MANIFESTE = "manifeste.json"
EXCLUS = {"statut.json", "statut.json.tmp", "bot-or", "club-alpinus-bot-or-1000cc-afadbe9.mp4"}
COMMIT = re.compile(r"[0-9a-f]{40}")
BUILD = re.compile(r"[0-9a-f]{20}")
SHA256 = re.compile(r"[0-9a-f]{64}")
TAILLE_MAX = 2 * 1024**3


class Refus(RuntimeError):
    """Un échec que le bot peut expliquer à la personne qui a lancé la commande."""


def empreinte(chemin):
    with chemin.open("rb") as fichier:
        return hashlib.file_digest(fichier, "sha256").hexdigest()


def chemin_sur(nom):
    chemin = PurePosixPath(nom)
    if (str(chemin) != nom or chemin.is_absolute() or "\\" in nom or ":" in nom
            or not nom.isprintable() or any(p in {".", ".."} or p.startswith(".") for p in chemin.parts)
            or not chemin.parts):
        raise Refus("Chemin interdit dans l’artefact.")
    return chemin


def fichier_de_jeu(nom):
    chemin = chemin_sur(nom)
    return nom in FICHIERS_JEU or (
        len(chemin.parts) > 1 and chemin.parts[0] == "web"
        and EXCLUS.isdisjoint(chemin.parts[1:])
    )


def valider_manifeste(manifeste, commit):
    if (not isinstance(manifeste, dict) or set(manifeste) != {"format", "commit", "build", "fichiers"}
            or manifeste["format"] != 1 or not COMMIT.fullmatch(commit) or manifeste["commit"] != commit
            or not isinstance(manifeste["build"], str) or not BUILD.fullmatch(manifeste["build"])):
        raise Refus("Manifeste incompatible ou commit différent de celui confirmé.")
    fichiers = manifeste["fichiers"]
    if (not isinstance(fichiers, dict) or not FICHIERS_REQUIS.issubset(fichiers)
            or not all(fichier_de_jeu(nom) and isinstance(somme, str) and SHA256.fullmatch(somme)
                       for nom, somme in fichiers.items())):
        raise Refus("Liste des fichiers ou empreintes invalide dans le manifeste.")


def liste_packs(page, attribut):
    bloc = re.search(rf"window\.{attribut} = (\{{[^\n]*\}});", page)
    if not bloc:
        raise Refus(f"Liste {attribut} absente de la page web.")
    try:
        return json.loads(bloc[1], object_pairs_hook=objet_unique)
    except ValueError as exc:
        raise Refus(f"Liste {attribut} illisible.") from exc


def verifier_packs(noms, fichiers):
    if not noms or not all(isinstance(nom, str) for nom in noms) or len(set(noms)) != len(noms):
        raise Refus("Liste des packs vide ou répétée.")
    for nom in noms:
        motif = re.fullmatch(r"index-([0-9a-f]{16})\.pck", nom)
        if (not motif or not fichiers.get(f"web/{nom}", "").startswith(motif[1])
                or f"web/{nom}.br" not in fichiers):
            raise Refus(f"Pack absent ou mal nommé : {nom}.")


def verifier_trajectoires(page, fichiers):
    verifier_packs(list(liste_packs(page, "GGK_TRAJECTOIRES").values()), fichiers)


def verifier_cartes(page, fichiers, web):
    packs = liste_packs(page, "GGK_CARTES")
    if not all(isinstance(fiche, dict) and set(fiche) == {"nom", "taille"}
               and type(fiche["taille"]) is int and fiche["taille"] > 0 for fiche in packs.values()):
        raise Refus("Liste des packs de cartes invalide.")
    verifier_packs([fiche["nom"] for fiche in packs.values()], fichiers)
    if any((web / fiche["nom"]).stat().st_size != fiche["taille"] for fiche in packs.values()):
        raise Refus("Taille d’une carte incorrecte dans la page web.")


def generer(dossier, commit, version, *, trajectoires=False, cartes=False):
    fichiers = {}
    for chemin in sorted(dossier.rglob("*")):
        if chemin.is_symlink() or not (chemin.is_dir() or chemin.is_file()):
            raise Refus("Type de fichier interdit dans la construction.")
        if chemin.is_file():
            fichiers[chemin.relative_to(dossier).as_posix()] = empreinte(chemin)
    manifeste = {"format": 1, "commit": commit, "build": json.loads(version.read_text())["build"], "fichiers": fichiers}
    valider_manifeste(manifeste, commit)
    web = dossier / "web"
    page = (web / "index.html").read_text(encoding="utf-8")
    if trajectoires:
        verifier_trajectoires(page, fichiers)
    if cartes:
        verifier_cartes(page, fichiers, web)
    (dossier / MANIFESTE).write_text(json.dumps(manifeste, indent=2) + "\n", encoding="utf-8")
    print(f"Manifeste du commit {commit}, version réseau {manifeste['build']}, {len(fichiers)} fichiers.")


def extraire(archive, dossier, commit):
    try:
        with zipfile.ZipFile(archive) as zip_:
            fichiers = {}
            dirs = set()
            taille = 0
            for entree in zip_.infolist():
                nom = entree.orig_filename.removesuffix("/")
                chemin_sur(nom)
                dossier_zip = entree.is_dir()
                type_ = stat.S_IFMT(entree.external_attr >> 16)
                if (nom in fichiers or nom in dirs or type_ not in (0, stat.S_IFDIR if dossier_zip else stat.S_IFREG)
                        or entree.flag_bits & 1):
                    raise Refus("Lien, fichier spécial ou entrée en double dans l’artefact.")
                if dossier_zip:
                    dirs.add(nom)
                else:
                    fichiers[nom] = entree
                    taille += entree.file_size
            if (len(fichiers) + len(dirs) > 2000 or taille > TAILLE_MAX or MANIFESTE not in fichiers
                    or fichiers[MANIFESTE].file_size > 512 * 1024):
                raise Refus("Artefact trop volumineux ou sans manifeste.")
            manifeste = json.loads(zip_.read(fichiers.pop(MANIFESTE)), object_pairs_hook=objet_unique)
            valider_manifeste(manifeste, commit)
            if set(fichiers) != set(manifeste["fichiers"]):
                raise Refus("Le contenu de l’artefact diffère du manifeste.")
            parents = {p.as_posix() for nom in fichiers for p in PurePosixPath(nom).parents}
            if not dirs.issubset(parents) or not fichiers.keys().isdisjoint(parents):
                raise Refus("Arborescence de l’artefact invalide.")
            for nom, entree in fichiers.items():
                cible = dossier / nom
                cible.parent.mkdir(parents=True, exist_ok=True)
                with zip_.open(entree) as source, cible.open("xb") as destination:
                    shutil.copyfileobj(source, destination)
                if empreinte(cible) != manifeste["fichiers"][nom]:
                    raise Refus(f"Empreinte SHA-256 incorrecte pour {nom}.")
            return manifeste
    except (zipfile.BadZipFile, ValueError, UnicodeError, NotImplementedError) as exc:
        raise Refus("Archive ZIP ou manifeste illisible.") from exc


def objet_unique(paires):
    resultat = dict(paires)
    if len(resultat) != len(paires):
        raise ValueError("Clé répétée dans le manifeste.")
    return resultat


if __name__ == "__main__":
    generer(Path(sys.argv[1]), sys.argv[2], Path(sys.argv[3]),
            trajectoires="--trajectoires" in sys.argv[4:], cartes="--cartes" in sys.argv[4:])
