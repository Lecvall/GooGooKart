"""Rattachement historique exclusivement local, après vérification humaine."""
import argparse
import getpass
from pathlib import Path
try:
    from . import comptes
except ImportError:
    import comptes


def rattacher(base, pseudo, mot=None, *, compte_existant=None):
    """L'opérateur choisit explicitement entre création locale et compte vérifié."""
    with comptes.connexion(base, ecriture=True) as db:
        if "record_id" not in {r[1] for r in db.execute("PRAGMA table_info(traces)")}:
            raise comptes.Refus(409, "Démarrer le service à jour pour migrer les résultats avant rattachement.")
        existe = any(db.execute(f"SELECT 1 FROM {table} WHERE pseudo=? AND compte_id IS NULL", (pseudo,)).fetchone()
                     for table in ("records", "victoires_or"))
        if not existe:
            raise comptes.Refus(404, "Aucun historique libre pour ce pseudo exact.")
        if compte_existant is None:
            cible, _ = comptes.identifiants({"pseudo": pseudo, "mot_de_passe": mot})
            if cible != pseudo:
                raise comptes.Refus(400, "Espaces de bord. Créez d'abord le compte séparément.")
            identifiant = comptes.creer_compte(db, cible, mot)
        else:
            if mot is not None:
                raise comptes.Refus(400, "Aucun mot de passe pour un compte existant.")
            cible = compte_existant
            compte = db.execute("SELECT id,cle FROM comptes WHERE pseudo=?", (cible,)).fetchone()
            if compte is None:
                raise comptes.Refus(404, "Compte cible exact introuvable.")
            if compte["cle"] != comptes.cle(pseudo):
                raise comptes.Refus(409, "Le pseudo historique ne correspond pas au compte vérifié.")
            identifiant = compte["id"]
        for table, dimensions in (("records", "piste,cc"), ("victoires_or", "piste,medaille")):
            conflit = db.execute(f"""SELECT {dimensions} FROM {table} h JOIN {table} c USING({dimensions})
                WHERE h.pseudo=? AND h.compte_id IS NULL AND c.compte_id=? LIMIT 1""",
                (pseudo, identifiant)).fetchone()
            if conflit:
                raise comptes.Refus(409, f"Conflit dans {table} {tuple(conflit)}. Aucun rattachement effectué.")
            db.execute(f"UPDATE {table} SET compte_id=?,pseudo=? WHERE pseudo=? AND compte_id IS NULL",
                       (identifiant, cible, pseudo))
        comptes.reconnaitre_or_historique(db, identifiant)
        return identifiant


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--base", type=Path, default=Path.home() / ".local/share/googookart/speedrun.sqlite3")
    parser.add_argument("action", choices=("rattacher", "rattacher-existant"))
    args = parser.parse_args()
    if not args.base.is_file():
        parser.error("Base existante requise ; démarrer d'abord le service pour la migration.")
    pseudo = input("Pseudo historique exact, vérifié humainement : ")
    try:
        if args.action == "rattacher-existant":
            cible = input("Pseudo exact du compte dont le titulaire a été vérifié : ")
            rattacher(args.base, pseudo, compte_existant=cible)
        else:
            mot = getpass.getpass("Nouveau mot de passe (12 à 128 caractères) : ")
            confirmation = getpass.getpass("Confirmer le mot de passe : ")
            if mot != confirmation:
                parser.error("Les mots de passe diffèrent.")
            rattacher(args.base, pseudo, mot)
    except (comptes.Refus, ValueError) as exc:
        parser.error(str(exc))
    print("Historique rattaché. Aucune session de jeu créée.")


if __name__ == "__main__":
    main()
