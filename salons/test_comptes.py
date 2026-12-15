"""Contrat comptes, héritage, cookies et sécurité, sur SQLite et HTTP locaux."""
from concurrent.futures import ThreadPoolExecutor
from contextlib import closing
from datetime import datetime, timezone
from http.client import HTTPConnection
from http.cookies import SimpleCookie
import json
import os
from pathlib import Path
import sqlite3
import subprocess
import tempfile
import threading
import unittest
from unittest.mock import patch

from salons.test_lobby import ServeurLocal, lobby, comptes, comptes_admin

MOT = "mon secret assez long"
ORIGINE = "https://googookart.davidtom.ovh"
WEB = {"X-GGK-Web": "1", "Origin": ORIGINE, "Sec-Fetch-Site": "same-origin"}


def date(texte):
    return int(datetime.fromisoformat(texte).replace(tzinfo=timezone.utc).timestamp())


class ComptesHTTP(ServeurLocal):
    def test_identifiants_et_erreurs_json(self):
        for pseudo, mot in (("ab", MOT), ("a" * 25, MOT), ("a\nb", MOT), ([], MOT),
                            ("Valide", "x" * 11), ("Valide", "x" * 129), ("Valide", None),
                            ("Valide", "\ud800" * 12)):
            with self.subTest(pseudo=pseudo, mot=mot), patch.object(comptes, "deriver") as h:
                code, resultat = self.api("POST", "/api/compte/inscription", {"pseudo": pseudo, "mot_de_passe": mot})
                self.assertEqual(code, 400)
                self.assertEqual(set(resultat), {"erreur"})
                h.assert_not_called()
        code, resultat = self.api("POST", "/api/compte/inscription", {"pseudo": "  Élodie  ", "mot_de_passe": "x" * 128})
        self.assertEqual((code, resultat["pseudo"]), (200, "Élodie"))
        self.assertEqual(set(resultat), {"pseudo", "jeton", "expiration"})
        self.assertEqual(self.entetes_reponse["Cache-Control"], "no-store")
        session = resultat["jeton"]
        self.assertEqual(self.api("GET", "/api/compte/moi", jeton=session),
                         (200, {"pseudo": "Élodie", "expiration": resultat["expiration"]}))
        self.assertEqual(self.api("POST", "/api/compte/inscription", {"pseudo": "e\u0301LODIE", "mot_de_passe": MOT})[0], 409)
        for chemin in ("/api/compte/moi", "/api/or"):
            self.assertEqual(self.api("GET", chemin)[0], 401)
        self.assertEqual(self.api("POST", "/api/compte/ticket", {"pseudo": "Élodie"}, session)[0], 400)
        self.assertEqual(self.api("GET", "/api/inconnue")[0], 404)
        self.assertEqual(self.api("DELETE", "/api/compte/moi")[0], 405)
        self.assertEqual(self.api("POST", "/api/compte/connexion", {"pseudo": "Élodie", "mot_de_passe": MOT})[0], 401)
        self.assertEqual(self.api("POST", "/api/compte/connexion", {"pseudo": "Inconnu", "mot_de_passe": MOT})[0], 401)
        self.assertEqual(self.api("POST", "/api/compte/ticket", {}, session, {"Content-Type": "text/plain"})[0], 415)
        self.assertEqual(self.api("POST", "/api/compte/ticket", [], session)[0], 400)

    def test_hash_sel_et_secrets_non_stockes(self):
        premier, second = self.inscrire("Première"), self.inscrire("Seconde")
        preuve = self.preuve(premier)
        ticket = self.api("POST", "/api/compte/ticket", {}, premier)[1]["ticket"]
        with comptes.connexion(lobby.BASE) as db:
            lignes = db.execute("SELECT sel,mot FROM comptes ORDER BY id").fetchall()
            self.assertEqual(len(lignes[0][0]), 16)
            self.assertEqual(len(lignes[0][1]), 32)
            self.assertNotEqual(tuple(lignes[0]), tuple(lignes[1]))
            contenu = "\n".join(db.iterdump())
            for secret in (MOT, premier, second, preuve, ticket):
                self.assertNotIn(secret, contenu)
            self.assertEqual(db.execute("PRAGMA foreign_keys").fetchone()[0], 1)
        self.assertEqual(os.stat(lobby.BASE).st_mode & 0o777, 0o600)
        self.assertEqual(os.stat(lobby.BASE.parent).st_mode & 0o777, 0o700)

    def test_heritage_visible_reserve_et_rattachement_local(self):
        # Le schéma réel avant les comptes, sans aucune colonne de propriété.
        with sqlite3.connect(lobby.BASE) as db:
            for table in ("records", "victoires_or"):
                db.execute(f"DROP TABLE {table}")
            db.execute("""CREATE TABLE records(piste TEXT,cc INTEGER,pseudo TEXT,pilote TEXT,
                temps INTEGER,meilleur INTEGER,passages TEXT,date TEXT,PRIMARY KEY(piste,cc,pseudo))""")
            db.execute("CREATE TABLE victoires_or(pseudo TEXT,piste TEXT,date TEXT,PRIMARY KEY(pseudo,piste))")
            db.execute("INSERT INTO records VALUES (?,?,?,?,?,?,?,?)", ("googoo", 1000, "Camille", "hmigo", 100, 100, "[100]", "2025-01-01"))
            for piste in lobby.PISTES:
                db.execute("INSERT INTO victoires_or VALUES (?,?,?)", ("Camille", piste, "2025-01-01"))
        lobby.initialiser()
        lobby.initialiser()
        chemin = "/api/classement?piste=googoo&cylindree=1000&pseudo=Camille"
        code, public = self.api("GET", chemin)
        self.assertEqual((code, public["top"][0]["pseudo"], public["personnel"]), (200, "Camille", None))
        for pseudo in ("Camille", "cAMILLE", " Camille "):
            self.assertEqual(self.api("POST", "/api/compte/inscription", {"pseudo": pseudo, "mot_de_passe": MOT})[0], 409)
        attaquant = self.inscrire("Attaquant")
        self.assertIsNone(self.api("GET", chemin, jeton=attaquant)[1]["personnel"])
        self.assertFalse(self.api("GET", "/api/or?pseudo=Camille", jeton=attaquant)[1]["debloque"])
        for preuve in (None, attaquant, "Camille"):
            self.assertEqual(self.api("POST", "/interne/speedrun", {"preuve": preuve, "pseudo": "Camille",
                "victoire_or": True, "piste": "googoo", "cylindree": 1000}, lobby.JETON)[0], 401)
        # Une preuve valide reste liée à Attaquant, même si le serveur fournit Camille.
        preuve = self.preuve(attaquant)
        self.assertEqual(self.api("POST", "/interne/speedrun", {"preuve": preuve, "pseudo": "Camille",
            "piste": "googoo", "cylindree": 1000, "pilote": "hmigo", "passages": [50]}, lobby.JETON)[0], 200)
        with comptes.connexion(lobby.BASE) as db:
            ancien = db.execute("SELECT temps,compte_id FROM records WHERE pseudo='Camille'").fetchone()
            self.assertEqual(tuple(ancien), (100, None))
        comptes_admin.rattacher(lobby.BASE, "Camille", MOT)
        code, resultat = self.api("POST", "/api/compte/connexion", {"pseudo": "Camille", "mot_de_passe": MOT})
        self.assertEqual(code, 200)
        proprietaire = resultat["jeton"]
        self.assertEqual(self.api("GET", chemin, jeton=proprietaire)[1]["personnel"]["temps"], 100)
        self.assertTrue(self.api("GET", "/api/or", jeton=proprietaire)[1]["debloque"])
        with self.assertRaises(comptes.Refus):
            comptes_admin.rattacher(lobby.BASE, "Camille", MOT)

    def test_ticket_unique_expiration_et_references(self):
        session = self.inscrire()
        code, resultat = self.api("POST", "/api/compte/ticket", {}, session)
        ticket = resultat["ticket"]
        corps = {"ticket": ticket}
        for chemin in ("/interne/identite", "/interne/reference", "/interne/speedrun"):
            self.assertEqual(self.api("POST", chemin, corps)[0], 403)
            self.assertEqual(self.api("POST", chemin, corps, session)[0], 403)
        code, identite = self.api("POST", "/interne/identite", corps, lobby.JETON)
        self.assertEqual((code, identite["pseudo"], identite["debloque"]), (200, "Camille", False))
        self.assertEqual(self.api("POST", "/interne/identite", corps, lobby.JETON)[0], 401)
        reference = {"preuve": identite["preuve"], "piste": "googoo", "cylindree": 300, "pseudo": "Autre"}
        self.assertEqual(self.api("POST", "/interne/reference", reference, lobby.JETON), (200, {"top": [], "personnel": None}))
        ticket = self.api("POST", "/api/compte/ticket", {}, session)[1]["ticket"]
        maintenant = comptes.time.time()
        with patch.object(comptes.time, "time", return_value=maintenant + 60):
            self.assertEqual(self.api("POST", "/interne/identite", {"ticket": ticket}, lobby.JETON)[0], 401)
            for _ in range(8):
                self.assertEqual(self.api("POST", "/api/compte/ticket", {}, session)[0], 200)
            self.assertEqual(self.api("POST", "/api/compte/ticket", {}, session)[0], 429)

    def test_sessions_trois_mois_reprise_et_plus_de_32_courses(self):
        depart = date("2026-01-31T12:34:56")
        with patch.object(comptes.time, "time", return_value=depart):
            session = self.inscrire()
        expiration = date("2026-04-30T12:34:56")
        with patch.object(comptes.time, "time", return_value=depart + 86400):
            # Réouverture/migration de la même base et renouvellement du secret interne.
            lobby.initialiser()
            with patch.object(lobby, "JETON", "nouveau-secret-interne"):
                premier = self.preuve(session)
                for _ in range(40):
                    self.preuve(session)
                self.assertEqual(self.api("POST", "/interne/reference", {"preuve": premier,
                    "piste": "googoo", "cylindree": 300}, lobby.JETON)[0], 200)
            for _ in range(10):
                with patch.object(comptes, "limiter"):
                    self.assertEqual(self.api("POST", "/api/compte/connexion", {"pseudo": "Camille", "mot_de_passe": MOT})[0], 200)
            self.assertEqual(self.api("GET", "/api/compte/moi", jeton=session),
                             (200, {"pseudo": "Camille", "expiration": expiration}))
        with patch.object(comptes.time, "time", return_value=expiration - 1):
            self.assertEqual(self.api("GET", "/api/compte/moi", jeton=session)[0], 200)
        with patch.object(comptes.time, "time", return_value=expiration):
            self.assertEqual(self.api("GET", "/api/compte/moi", jeton=session)[0], 401)
            self.assertEqual(self.api("POST", "/interne/reference", {"preuve": premier,
                "piste": "googoo", "cylindree": 300}, lobby.JETON)[0], 401)

    def test_deconnexion_revoque_ticket_preuve_et_sauvegarde(self):
        session = self.inscrire()
        preuve = self.preuve(session)
        ticket = self.api("POST", "/api/compte/ticket", {}, session)[1]["ticket"]
        self.assertEqual(self.api("POST", "/api/compte/deconnexion", {}, session), (200, {}))
        self.assertEqual(self.api("GET", "/api/compte/moi", jeton=session)[0], 401)
        self.assertEqual(self.api("POST", "/interne/identite", {"ticket": ticket}, lobby.JETON)[0], 401)
        for d in ({"victoire_or": True}, {"pilote": "hmigo", "passages": [30]}):
            d.update(preuve=preuve, piste="googoo", cylindree=1000)
            self.assertEqual(self.api("POST", "/interne/speedrun", d, lobby.JETON)[0], 401)
        with comptes.connexion(lobby.BASE) as db:
            for table in ("sessions", "tickets", "preuves", "records", "victoires_or"):
                self.assertEqual(db.execute(f"SELECT count(*) FROM {table}").fetchone()[0], 0)

    def test_classement_web_avec_session_et_invite(self):
        session = self.inscrire()
        headers = WEB | {"Cookie": "__Host-ggk=" + session}
        chemin = "/api/classement?piste=googoo&cylindree=1000"
        self.assertEqual(self.api("POST", "/interne/speedrun", {"preuve": self.preuve(session),
            "piste": "googoo", "cylindree": 1000, "pilote": "hmigo", "passages": [50]}, lobby.JETON)[0], 200)
        self.assertEqual(self.api("GET", chemin, headers=headers)[1]["personnel"]["temps"], 50)
        self.assertEqual(self.api("GET", "/api/or", headers=headers)[0], 200)
        self.assertIsNone(self.api("GET", chemin, headers={"Cookie": headers["Cookie"]})[1]["personnel"])
        self.assertEqual(self.api("GET", chemin, headers=headers | {"Origin": "https://evil.example"})[0], 403)

    def test_cookie_web_persistant_et_csrf(self):
        donnees = {"pseudo": "Camille", "mot_de_passe": MOT}
        self.assertEqual(self.api("POST", "/api/compte/inscription", donnees, headers={"X-GGK-Web": "1"})[0], 403)
        self.assertEqual(self.api("POST", "/api/compte/inscription", donnees, headers=WEB | {"Origin": "https://evil.example"})[0], 403)
        code, resultat = self.api("POST", "/api/compte/inscription", donnees, headers=WEB)
        self.assertEqual(code, 200)
        self.assertEqual(set(resultat), {"pseudo", "expiration"})
        cookie = self.entetes_reponse["Set-Cookie"]
        morsel = SimpleCookie(cookie)["__Host-ggk"]
        self.assertTrue(morsel["secure"])
        self.assertTrue(morsel["httponly"])
        self.assertEqual(morsel["samesite"], "Strict")
        self.assertEqual(morsel["path"], "/")
        self.assertFalse(morsel["domain"])
        self.assertGreater(int(morsel["max-age"]), 89 * 86400 - 1)
        headers = WEB | {"Cookie": "__Host-ggk=" + morsel.value}
        lobby.initialiser()
        self.assertEqual(self.api("GET", "/api/compte/moi", headers=headers), (200, resultat))
        self.assertEqual(self.api("GET", "/api/compte/moi", headers={"Cookie": headers["Cookie"]})[0], 401)
        for changement in ({"Origin": "https://evil.example"}, {"Origin": "null"}, {"Sec-Fetch-Site": "cross-site"}, {"Origin": ""}):
            self.assertEqual(self.api("POST", "/api/compte/deconnexion", {}, headers=headers | changement)[0], 403)
        self.assertEqual(self.api("POST", "/api/compte/ticket", {}, headers=headers)[0], 200)
        self.assertEqual(self.api("POST", "/api/compte/deconnexion", {}, headers=headers)[0], 200)
        self.assertIn("Max-Age=0", self.entetes_reponse["Set-Cookie"])
        self.assertEqual(self.api("GET", "/api/compte/moi", headers=headers)[0], 401)
        code, resultat = self.api("POST", "/api/compte/connexion", donnees, headers=WEB)
        self.assertEqual(code, 200)
        self.assertNotIn("jeton", resultat)

    def test_limites_avant_calcul_couteux(self):
        for i in range(10):
            self.assertEqual(self.api("POST", "/api/compte/connexion", {"pseudo": f"Inconnu{i}", "mot_de_passe": MOT},
                headers={"X-Adresse-Joueur": "203.0.113.1"})[0], 401)
        with patch.object(comptes, "deriver") as h:
            self.assertEqual(self.api("POST", "/api/compte/connexion", {"pseudo": "Autre", "mot_de_passe": MOT},
                headers={"X-Adresse-Joueur": "203.0.113.1"})[0], 429)
            h.assert_not_called()
        comptes.tentatives.clear()
        for _ in range(5):
            self.assertEqual(self.api("POST", "/api/compte/connexion", {"pseudo": "Victime", "mot_de_passe": MOT})[0], 401)
        with patch.object(comptes, "deriver") as h:
            self.assertEqual(self.api("POST", "/api/compte/connexion", {"pseudo": "VICTIME", "mot_de_passe": MOT})[0], 429)
            h.assert_not_called()
        with comptes.calcul:
            self.assertEqual(self.api("POST", "/api/compte/inscription", {"pseudo": "Valide", "mot_de_passe": MOT})[0], 429)

    def test_echange_concurrent_ne_consomme_qu_une_fois(self):
        session = self.inscrire()
        ticket = self.api("POST", "/api/compte/ticket", {}, session)[1]["ticket"]
        def envoyer(_):
            with closing(HTTPConnection(self.connexion.host, self.connexion.port, timeout=5)) as conn:
                conn.request("POST", "/interne/identite", json.dumps({"ticket": ticket}),
                             {"Content-Type": "application/json", "Authorization": "Bearer " + lobby.JETON})
                reponse = conn.getresponse()
                reponse.read()
                return reponse.status
        with ThreadPoolExecutor(max_workers=8) as pool:
            codes = list(pool.map(envoyer, range(8)))
        self.assertEqual(sorted(codes), [200] + [401] * 7)

    def test_json_malforme_taille_et_authentification_invalide(self):
        for corps, attendu in (("{", 400), ("null", 400), ('"texte"', 400), ("x" * 8193, 413)):
            self.connexion.request("POST", "/api/compte/inscription", corps, {"Content-Type": "application/json"})
            reponse = self.connexion.getresponse()
            self.assertEqual(reponse.status, attendu)
            self.assertEqual(set(json.loads(reponse.read())), {"erreur"})
        for jeton in ("", "invalide", "a" * 200):
            self.assertEqual(self.api("GET", "/api/compte/moi", jeton=jeton)[0], 401)
        # L'absence de longueur et le chunking ne sont jamais interprétés comme JSON vide.
        self.connexion.request("POST", "/api/compte/inscription", headers={"Content-Type": "application/json", "Transfer-Encoding": "chunked"})
        reponse = self.connexion.getresponse()
        self.assertEqual(reponse.status, 400)
        self.assertEqual(set(json.loads(reponse.read())), {"erreur"})

    def test_saturation_threads_repond_json(self):
        with patch.object(self.serveur, "places", threading.BoundedSemaphore(0)):
            code, resultat = self.api("GET", "/api/salons")
        self.assertEqual(code, 503)
        self.assertIn("erreur", resultat)


class BornesUnitaires(unittest.TestCase):
    def test_trois_mois_calendaires_utc(self):
        for debut, fin in (("2026-01-31T12:34:56", "2026-04-30T12:34:56"),
                           ("2026-11-30T00:00:00", "2027-02-28T00:00:00"),
                           ("2027-11-30T00:00:00", "2028-02-29T00:00:00"),
                           ("2026-12-15T20:00:00", "2027-03-15T20:00:00")):
            self.assertEqual(comptes.expiration_session(date(debut)), date(fin))

    def test_scrypt_concurrence_et_parametres_bornes(self):
        entre, sortie = threading.Event(), threading.Event()
        def lent(*args, **kwargs):
            self.assertEqual(kwargs, {"salt": b"s" * 16, "n": 32768, "r": 8, "p": 1,
                                      "dklen": 32, "maxmem": 64 * 1024 * 1024})
            entre.set()
            sortie.wait(3)
            return b"x" * 32
        with patch.object(comptes.hashlib, "scrypt", side_effect=lent), ThreadPoolExecutor(max_workers=1) as pool:
            futur = pool.submit(comptes.deriver, MOT, b"s" * 16)
            self.assertTrue(entre.wait(2))
            try:
                with self.assertRaises(comptes.Refus) as refus:
                    comptes.deriver(MOT, b"s" * 16)
                self.assertEqual(refus.exception.statut, 429)
            finally:
                sortie.set()
            self.assertEqual(futur.result(), b"x" * 32)

    def test_deploiement_preserve_videos_reellement(self):
        script = Path("outils/deployer_pi.sh").read_text()
        lignes = [l for l in script.splitlines() if l.startswith("rsync ") and '"$dossier/web/"' in l]
        self.assertEqual(len(lignes), 2)
        for ligne in lignes:
            self.assertIn("--exclude=bot-or/", ligne)
            self.assertIn("--exclude=club-alpinus-bot-or-1000cc-afadbe9.mp4", ligne)
        with tempfile.TemporaryDirectory() as temporaire:
            racine = Path(temporaire)
            source, destination = racine / "source", racine / "destination"
            source.mkdir()
            (destination / "bot-or").mkdir(parents=True)
            (destination / "bot-or/film.mp4").write_bytes(b"video")
            film = destination / "club-alpinus-bot-or-1000cc-afadbe9.mp4"
            film.write_bytes(b"video")
            (destination / "ancien.js").write_text("ancien")
            subprocess.run(["rsync", "-ac", "--delete", "--exclude=bot-or/",
                            "--exclude=club-alpinus-bot-or-1000cc-afadbe9.mp4", str(source) + "/", str(destination) + "/"], check=True)
            self.assertEqual(film.read_bytes(), b"video")
            self.assertEqual((destination / "bot-or/film.mp4").read_bytes(), b"video")
            self.assertFalse((destination / "ancien.js").exists())


if __name__ == "__main__":
    unittest.main()
