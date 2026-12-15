"""Rattachement historique exclusivement local, après vérification humaine."""
import argparse
import getpass
from pathlib import Path
try:
    from . import comptes
except ImportError:
    import comptes


def rattacher(base, pseudo, mot):
    # Aucun compte créé par Internet ne peut passer par cette exception.
    with comptes.connexion(base, ecriture=True) as db:
        for table in ("records", "victoires_or"):
            if db.execute(f"SELECT 1 FROM {table} WHERE pseudo=? AND compte_id IS NOT NULL", (pseudo,)).fetchone():
                raise comptes.Refus(409, "Ce pseudo historique est déjà rattaché.")
        existe = any(db.execute(f"SELECT 1 FROM {table} WHERE pseudo=?", (pseudo,)).fetchone()
                     for table in ("records", "victoires_or"))
        if not existe:
            raise comptes.Refus(404, "Pseudo historique exact introuvable.")
        pseudo_valide, _ = comptes.identifiants({"pseudo": pseudo, "mot_de_passe": mot})
        if pseudo_valide != pseudo:
            raise comptes.Refus(400, "Ce pseudo historique nécessite une migration manuelle (espaces).")
        identifiant = comptes.creer_compte(db, pseudo, mot, historique=True)
        for table in ("records", "victoires_or"):
            db.execute(f"UPDATE {table} SET compte_id=? WHERE pseudo=? AND compte_id IS NULL", (identifiant, pseudo))
        return identifiant


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--base", type=Path, default=Path.home() / ".local/share/googookart/speedrun.sqlite3")
    parser.add_argument("action", choices=("rattacher",))
    args = parser.parse_args()
    if not args.base.is_file():
        parser.error("Base existante requise ; démarrer d'abord le service pour la migration.")
    pseudo = input("Pseudo historique exact, vérifié humainement : ")
    mot = getpass.getpass("Nouveau mot de passe (12 à 128 caractères) : ")
    confirmation = getpass.getpass("Confirmer le mot de passe : ")
    if mot != confirmation:
        parser.error("Les mots de passe diffèrent.")
    try:
        rattacher(args.base, pseudo, mot)
    except (comptes.Refus, ValueError) as exc:
        parser.error(str(exc))
    print("Compte créé et historique rattaché. Aucune session de jeu créée.")


if __name__ == "__main__":
    main()
