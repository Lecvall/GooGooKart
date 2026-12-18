import base64
from contextlib import closing
from fractions import Fraction
import json
import math
import os
from pathlib import Path
import sqlite3
import tempfile
import unittest
from unittest.mock import patch

from outils import convertir_classements as drift
from salons import comptes

with patch.dict(os.environ, RUNTIME_DIRECTORY=tempfile.gettempdir()):
    from salons import lobby


def trace_synthetique():
    echantillons = []
    for i, x in enumerate((0, 10, 100, 110, 150)):
        # Le signe opposé représente la même rotation.
        pose = drift.POSE.pack(x, 0, 0, 0, 0, 0, 30000 * (-1) ** i)
        impulsion = drift.APPUI if i in (1, 3) else 0
        palier = i | (drift.REPLACE if i in (2, 4) else 0)
        echantillons.append(pose + bytes((0, 0, 255, 0, 4 | impulsion, palier, i, 0)))
    return drift.ENTETE + b"".join(echantillons)


class Conversion(unittest.TestCase):
    def test_interpolation(self):
        points = ((1000, 1500), (2000, 2400), (3500, 4000), (4500, 4600))
        for ancien, nouveau in points:
            self.assertEqual(drift.interpoler(ancien, points), nouveau)
        self.assertEqual(drift.interpoler(1500, points), 1950)
        self.assertEqual(drift.interpoler(2750, points), 3200)
        self.assertEqual(drift.interpoler(4000, points), 4300)
        for points in drift.POINTS.values():
            for a, b in zip(points, points[1:]):
                self.assertTrue(a[0] < b[0] and a[1] < b[1])

    def test_extrapolation(self):
        points = ((1000, 1500), (2000, 2200), (3000, 3060), (4000, 4020))
        self.assertEqual(drift.interpoler(501, points), Fraction(1503, 2))
        self.assertEqual(drift.interpoler(5000, points), 5025)

    def test_passages(self):
        meilleur, passages = drift.convertir_passages(4003, 4451, [1100, 2078, 4003])
        self.assertEqual(passages, [1223, 2311, 4451])
        self.assertEqual(meilleur, 1088)

    def test_reechantillonnage(self):
        trace = trace_synthetique()
        convertie = drift.reechantillonner(trace, 400)
        self.assertEqual(lobby.decoder_trace(base64.b64encode(convertie).decode()), convertie)
        poses = [drift.POSE.unpack_from(convertie, i) for i in range(4, len(convertie), drift.TAILLE)]
        self.assertEqual([p[0] for p in poses], [0, 5, 10, 10, 100, 105, 110, 110, 150])
        self.assertTrue(all(abs(math.hypot(*p[3:]) - 32767) < 1 for p in poses))
        self.assertEqual([i for i, v in enumerate(convertie[28::28]) if v & drift.APPUI], [2, 6])
        self.assertEqual([i for i, v in enumerate(convertie[29::28]) if v & drift.REPLACE], [4, 8])
        with self.assertRaisesRegex(ValueError, "Trop d’événements"):
            drift.reechantillonner(trace, 100)


class Migration(unittest.TestCase):
    def setUp(self):
        dossier = self.enterContext(tempfile.TemporaryDirectory())
        self.base = Path(dossier) / "speedrun.sqlite3"
        with closing(sqlite3.connect(self.base)) as db:
            db.execute("PRAGMA journal_mode=WAL")
            with db:
                comptes.initialiser(db)
                db.execute("INSERT INTO comptes VALUES (1,'Camille','camille',X'00',X'00',0)")
                db.execute("INSERT INTO karts_medailles VALUES (1,'or')")
                db.execute("INSERT INTO victoires_or(pseudo,piste,date,compte_id,medaille) "
                           "VALUES ('Camille','googoo','2026-01-01',1,'or')")
                # Deux temps valent 27483 ms après l'arrondi de la courbe
                # et un ex æquo existant doit garder le même rang.
                for nom, cc, temps in (("Camille", 1000, 23576), ("Alice", 1000, 23577),
                                       ("Charlie", 1000, 23577), ("Émile", 150, 50000)):
                    db.execute("INSERT INTO records(piste,cc,pseudo,pilote,temps,meilleur,passages,date,compte_id) "
                               "VALUES ('googoo',?,?,'remy',?,10000,?,datetime('now'),?)",
                               (cc, nom, temps, json.dumps([10000, temps]), 1 if nom == "Camille" else None))
                db.execute("INSERT INTO traces(record_id,trace) SELECT id,? FROM records WHERE compte_id=1",
                           (trace_synthetique(),))

    def contenu(self, base):
        with closing(sqlite3.connect(base)) as db:
            return list(db.iterdump())

    def archives_et_medailles(self):
        with closing(sqlite3.connect(self.base)) as db:
            return (db.execute("SELECT * FROM records WHERE cc=150").fetchall(),
                    db.execute("SELECT * FROM victoires_or").fetchall(),
                    db.execute("SELECT * FROM karts_medailles").fetchall())

    def test_essai_et_idempotence(self):
        avant = self.contenu(self.base)
        archives_et_medailles = self.archives_et_medailles()
        dossier = set(self.base.parent.iterdir())
        donnees = self.base.read_bytes()
        messages = []
        drift.convertir_base(self.base, afficher=messages.append)
        self.assertIn("Essai terminé en lecture seule.", messages)
        self.assertEqual(self.base.read_bytes(), donnees)
        self.assertEqual(set(self.base.parent.iterdir()), dossier)

        drift.convertir_base(self.base, appliquer=True, afficher=messages.append)
        sauvegardes = list(self.base.parent.glob("*.avant-drift-*.sqlite3"))
        self.assertEqual(len(sauvegardes), 1)
        self.assertEqual(self.contenu(sauvegardes[0]), avant)
        with closing(sqlite3.connect(self.base)) as db:
            self.assertEqual(db.execute("SELECT nom FROM migrations").fetchall(), [(drift.MIGRATION,)])
            top = lobby.classement("googoo", 1000, "Camille", db=db)["top"]
            self.assertEqual([(r["pseudo"], r["temps"], r["rang"]) for r in top],
                             [("Camille", 27483, 1), ("Alice", 27484, 2), ("Charlie", 27484, 2)])
            revue = lobby.trace("googoo", 1000, "Camille", db=db)
            self.assertEqual(revue["passages"][-1], 27483)
            self.assertIsNotNone(lobby.decoder_trace(revue["trace"]))

        apres = self.contenu(self.base)
        self.assertEqual(self.archives_et_medailles(), archives_et_medailles)
        drift.convertir_base(self.base, appliquer=True, afficher=messages.append)
        self.assertEqual(messages[-1], "Conversion déjà appliquée.")
        self.assertEqual(self.contenu(self.base), apres)
        self.assertEqual(list(self.base.parent.glob("*.avant-drift-*.sqlite3")), sauvegardes)

    def test_transaction_annulee_si_echec(self):
        with closing(sqlite3.connect(self.base)) as db, db:
            db.execute("""CREATE TRIGGER refuser BEFORE UPDATE ON traces
                          BEGIN SELECT RAISE(ABORT, 'trace en lecture seule'); END""")
        avant = self.contenu(self.base)
        with self.assertRaisesRegex(sqlite3.IntegrityError, "trace en lecture seule"):
            drift.convertir_base(self.base, appliquer=True, afficher=lambda _: None)
        self.assertEqual(self.contenu(self.base), avant)

    def test_essai_lit_le_wal_sans_le_modifier(self):
        with closing(sqlite3.connect(self.base)) as db:
            with db:
                db.execute("UPDATE records SET pseudo='Zoé' WHERE compte_id=1")
            wal = self.base.with_name(self.base.name + "-wal")
            shm = self.base.with_name(self.base.name + "-shm")
            avant = (self.base.read_bytes(), wal.read_bytes(), shm.read_bytes())
            messages = []
            drift.convertir_base(self.base, afficher=messages.append)
            self.assertTrue(any("Zoé" in ligne for ligne in messages))
            self.assertEqual((self.base.read_bytes(), wal.read_bytes(), shm.read_bytes()), avant)


if __name__ == "__main__":
    unittest.main()
