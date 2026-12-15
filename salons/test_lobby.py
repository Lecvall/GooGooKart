"""Vérifie les contrats HTTP du lobby sans lancer de processus Godot."""
from contextlib import ExitStack
import hashlib
import json
import os
from pathlib import Path
import tempfile
import threading
import time
import unittest
from http.client import HTTPConnection
from unittest.mock import patch

with patch.dict(os.environ, RUNTIME_DIRECTORY=tempfile.gettempdir()):
    from salons import lobby
    from salons import comptes, comptes_admin


class ServeurLocal(unittest.TestCase):
    def setUp(self):
        ressources = ExitStack()
        self.addCleanup(ressources.close)
        racine = Path(ressources.enter_context(tempfile.TemporaryDirectory()))
        (racine / "web").mkdir()
        self.officiel = racine / "web/statut.json"
        ressources.enter_context(patch.multiple(lobby, RACINE=racine, ETATS=racine, BASE=racine / "records.sqlite3", salons={}, creations={}, LIMITE=6))
        ressources.enter_context(patch.object(comptes, "tentatives", {}))
        lobby.initialiser()
        self.popen = ressources.enter_context(patch.object(lobby.subprocess, "Popen"))
        serveur = ressources.enter_context(lobby.ServeurHTTP(("127.0.0.1", 0), lobby.API))
        self.serveur = serveur
        thread = threading.Thread(target=serveur.serve_forever)
        thread.start()
        self.addCleanup(thread.join)
        self.addCleanup(serveur.shutdown)
        self.connexion = HTTPConnection("127.0.0.1", serveur.server_port, timeout=2)
        self.addCleanup(self.connexion.close)
        self.adresses = 0

    def api(self, methode, chemin, donnees=None, jeton=None, headers=None):
        self.adresses += 1
        entetes = {"Content-Type": "application/json", "X-Adresse-Joueur": f"192.0.2.{self.adresses % 254 + 1}"}
        if jeton is not None:
            entetes["Authorization"] = "Bearer " + jeton
        entetes.update(headers or {})
        self.connexion.request(methode, chemin, json.dumps(donnees) if donnees is not None else None, entetes)
        reponse = self.connexion.getresponse()
        self.entetes_reponse = dict(reponse.getheaders())
        return reponse.status, json.loads(reponse.read())

    def inscrire(self, pseudo="Camille"):
        code, resultat = self.api("POST", "/api/compte/inscription",
                                  {"pseudo": pseudo, "mot_de_passe": "mon secret assez long"})
        self.assertEqual(code, 200, resultat)
        return resultat["jeton"]

    def preuve(self, jeton):
        code, resultat = self.api("POST", "/api/compte/ticket", {}, jeton)
        self.assertEqual(code, 200, resultat)
        code, resultat = self.api("POST", "/interne/identite", {"ticket": resultat["ticket"]}, lobby.JETON)
        self.assertEqual(code, 200, resultat)
        return resultat["preuve"]

    def requete(self, donnees=None):
        if donnees is None:
            self.connexion.request("GET", "/api/salons")
        else:
            self.connexion.request("POST", "/api/salons", json.dumps(donnees), {"Content-Type": "application/json"})
        reponse = self.connexion.getresponse()
        return reponse.status, json.loads(reponse.read())

    def course(self, **options):
        return self.requete(dict(nom="Course privée", mode="Course", max=2, piste="voie_lardon") | options)


class API(ServeurLocal):
    def test_course_et_etat_godot(self):
        code, entree = self.course(bots=1, bots_niveau="difficile", mot_de_passe="secret",
                                   pilotes_uniques=True, objets=["mine", "eau"])
        self.assertEqual(code, 201)
        self.assertEqual(entree, dict(nom="Course privée", adresse=f"{lobby.URL}/9101", mode="Course",
                                     max=2, cylindree=300, rattrapage=True, bot_or=False, bot_medaille="", fantomes=False, piste_id="voie_lardon", arene="La Voie Lardon", bots=1,
                                     bots_niveau="difficile", mot_de_passe=True, pilotes_uniques=True,
                                     objets=["turbo", "triple_turbo", "aspiration"]))
        commande, = self.popen.call_args.args
        self.assertEqual(commande[commande.index("--mode"):], [
            "--mode", "course", "--piste", "res://modes/course/voie_lardon/voie_lardon.tscn",
            "--cylindree", "300", "--attendre-humain", "--bots", "1", "--bots-niveau", "difficile",
            "--pilotes-uniques",
        ])
        self.assertNotIn("--arene", commande)
        env = self.popen.call_args.kwargs["env"]
        self.assertEqual(env["GOOGOO_EMPREINTE"], hashlib.sha256((env["GOOGOO_SEL"] + "secret").encode()).hexdigest())
        self.assertEqual(self.requete(), (200, [entree | dict(joueurs=0, etat="demarrage", bots_presents=0)]))

        lobby.salons[9101]["statut"].write_text(json.dumps(dict(horodatage=time.time(), joueurs=1, etat="course",
                                                               bots=1, arene="", pilotes_pris=["pilote"], build="abc")))
        self.assertEqual(self.requete(), (200, [entree | dict(joueurs=1, etat="course", bots_presents=1,
                                                            pilotes_pris=["pilote"], build="abc")]))

    def test_rattrapage(self):
        self.assertEqual(self.course(rattrapage=0)[0], 400)
        code, salon = self.course(rattrapage=False)
        self.assertEqual((code, salon["rattrapage"]), (201, False))
        self.assertIn("--sans-rattrapage", self.popen.call_args.args[0])

    def test_bot_or(self):
        for valeur in ("false", 1, None):
            self.assertEqual(self.course(bot_or=valeur)[0], 400)
        self.assertEqual(self.course(mode="Bataille", arene="mine", bot_or=True)[0], 400)
        for bots in (0, 3):
            code, entree = self.course(bot_or=True, bots=bots)
            self.assertEqual((code, entree["bots"]), (201, bots))
            self.assertIn("--fantomes", self.popen.call_args.args[0])
            self.assertTrue(self.requete()[1][-1]["bot_or"])

    def test_progression_or(self):
        lobby.initialiser()
        lobby.classement("googoo", 300, "Zoé", dict(pilote="hmigo", passages=[12345]))
        with lobby.closing(lobby.sqlite3.connect(lobby.BASE)) as db:
            db.execute("DROP TABLE victoires_or")  # État du Pi avant migration
        lobby.initialiser()
        comptes_admin.rattacher(lobby.BASE, "Zoé", "mon secret assez long")
        code, resultat = self.api("POST", "/api/compte/connexion", {"pseudo": "Zoé", "mot_de_passe": "mon secret assez long"})
        self.assertEqual(code, 200)
        session = resultat["jeton"]
        preuve = self.preuve(session)
        self.course(bot_or=True, cylindree=1000)
        self.assertEqual(self.popen.call_args.kwargs["env"]["GOOGOO_SPEEDRUN"], lobby.JETON)

        def envoyer(piste, cc=1000, jeton=lobby.JETON):
            donnees = dict(victoire_or=True, piste=piste, cylindree=cc, pseudo="usurpateur", preuve=preuve)
            self.connexion.request("POST", "/interne/speedrun", json.dumps(donnees),
                                   {"Content-Type": "application/json", "Authorization": "Bearer " + jeton})
            reponse = self.connexion.getresponse()
            reponse.read()
            return reponse.status

        def lire():
            self.connexion.request("GET", "/api/or?pseudo=usurpateur", headers={"Authorization": "Bearer " + session})
            reponse = self.connexion.getresponse()
            self.assertEqual(reponse.status, 200)
            return json.loads(reponse.read())

        self.assertEqual(envoyer("googoo", jeton="faux"), 403)
        self.assertEqual(envoyer("googoo", 500), 400)
        self.assertEqual(envoyer("inconnue"), 400)
        self.assertFalse(lire()["circuits"])
        for n, piste in enumerate(lobby.PISTES, 1):
            self.assertEqual(envoyer(piste), 200)
            self.assertEqual(envoyer(piste), 200)
            lobby.initialiser()
            self.assertEqual(lire(), dict(circuits=list(lobby.PISTES)[:n], total=len(lobby.PISTES), debloque=n == len(lobby.PISTES)))
        self.assertFalse(lobby.progression("zoé")["debloque"])
        self.assertEqual(lobby.classement("googoo", 300, "Zoé")["personnel"]["temps"], 12345)

    def test_speedrun(self):
        for invalide in ({"speedrun": 1}, {"speedrun": True, "max": 1},
                         {"speedrun": True, "mode": "Bataille", "arene": "palais"}):
            self.assertEqual(self.course(**invalide)[0], 400)
        code, salon = self.course(speedrun=True, max=1, mot_de_passe="privé")
        self.assertEqual((code, salon["speedrun"], salon["bots"], salon["objets"]), (201, True, 0, []))
        args, = self.popen.call_args.args
        self.assertIn("--speedrun", args)
        self.assertEqual(args[args.index("--balade")+1], "0")
        self.assertEqual(args[args.index("--joueurs-min")+1], "1")
        self.assertEqual(self.popen.call_args.kwargs["env"]["GOOGOO_SPEEDRUN"], lobby.JETON)
        self.assertNotIn(lobby.JETON, str(self.requete()))

    def test_classement(self):
        lobby.initialiser()
        session = self.inscrire("Zoé")
        preuve = self.preuve(session)
        def lire(piste="googoo", cc=300):
            self.connexion.request("GET", f"/api/classement?piste={piste}&cylindree={cc}&pseudo=usurpateur",
                                   headers={"Authorization": "Bearer " + session})
            reponse = self.connexion.getresponse()
            return reponse.status, json.loads(reponse.read())

        def envoyer(pseudo, passages, jeton=lobby.JETON):
            p = preuve if pseudo == "Zoé" else self.preuve(self.inscrire("Joueur" + pseudo))
            donnees = dict(piste="googoo", cylindree=300, pilote="hmigo", pseudo="usurpateur", passages=passages, preuve=p)
            self.connexion.request("POST", "/interne/speedrun", json.dumps(donnees),
                                   {"Content-Type": "application/json", "Authorization": "Bearer " + jeton})
            reponse = self.connexion.getresponse()
            return reponse.status, json.loads(reponse.read())

        self.assertEqual(lire("absente")[0], 400)
        self.assertEqual(lire(cc=450)[0], 400)
        self.assertEqual(envoyer("Zoé", [1], "invalide")[0], 403)
        for passages in ([], [0], [True], [500, 300], [500, 500], [1.5]):
            self.assertEqual(envoyer("Zoé", passages)[0], 400)
        self.assertEqual(lire()[1]["top"], [])
        self.assertTrue(envoyer("Zoé", [300, 500, 900])[1]["record"])
        for i in range(12):
            self.assertEqual(envoyer(str(i), [100, 200, 300+i])[0], 200)
        lobby.initialiser()
        resultat = lire()[1]
        self.assertEqual([e["temps"] for e in resultat["top"]], list(range(300, 310)))
        self.assertEqual(resultat["personnel"]["meilleur"], 200)
        self.assertEqual(resultat["personnel"]["passages"], [300, 500, 900])
        self.assertFalse(envoyer("Zoé", [1000])[1]["record"])
        self.assertEqual(lire()[1]["personnel"]["temps"], 900)
        self.assertEqual(envoyer("Zoé", [305])[1]["rang"], 6)
        self.assertEqual(lire(cc=500)[1]["top"], [])
        self.assertEqual(lire("hmigo")[1]["top"], [])

    def test_cylindree(self):
        for valeur in (0, 50, 100, 150, 200, 250, 51, 1001, "500", 500.0, False, [], None):
            self.assertEqual(self.course(cylindree=valeur)[0], 400)
        self.popen.assert_not_called()
        for cc in (300, 500, 1000):
            code, entree = self.course(cylindree=cc)
            self.assertEqual((code, entree["cylindree"]), (201, cc))
            commande, = self.popen.call_args.args
            self.assertEqual(commande[commande.index("--cylindree") + 1], str(cc))
            self.assertEqual(self.requete()[1][-1]["cylindree"], cc)

    def test_defaut_speedrun(self):
        code, salon = self.course(speedrun=True, max=1, mot_de_passe="privé")
        self.assertEqual((code, salon["cylindree"]), (201, 300))
        commande, = self.popen.call_args.args
        self.assertEqual(commande[commande.index("--cylindree") + 1], "300")

    def test_anciens_records_conserves_sans_reclassement(self):
        lobby.initialiser()
        with lobby.closing(lobby.sqlite3.connect(lobby.BASE)) as db, db:
            for cc in (50, 100, 150, 200, 250, 500, 1000):
                db.execute("INSERT INTO records(piste,cc,pseudo,pilote,temps,meilleur,passages,date) VALUES (?,?,?,?,?,?,?,?)",
                           ("googoo", cc, "Zoé", "hmigo", 12000, 12000, "[12000]", "2026-01-01"))
        lobby.initialiser()
        lobby.initialiser()
        self.assertEqual(lobby.classement("googoo", 300, "Zoé")["top"], [])
        for cc in (500, 1000):
            self.assertEqual(lobby.classement("googoo", cc, "Zoé")["personnel"]["temps"], 12000)
        for cc in (50, 100, 150, 200, 250):
            with self.assertRaises(ValueError):
                lobby.classement("googoo", cc, "Zoé")
            with self.assertRaises(ValueError):
                lobby.classement("googoo", cc, "Zoé", dict(pilote="hmigo", passages=[11000]))
        with lobby.closing(lobby.sqlite3.connect(lobby.BASE)) as db:
            self.assertEqual(db.execute("SELECT COUNT(*) FROM records").fetchone()[0], 7)

    def test_piste_requise_et_chemins_refuses(self):
        donnees = dict(nom="Course", mode="Course", max=2)
        for options in ({}, {"arene": "voie_lardon"}, {"piste": ["voie_lardon"]}, {"piste": "piste_test"},
                        {"piste": "../voie_lardon.tscn"},
                        {"piste": "res://modes/course/voie_lardon/voie_lardon.tscn"}):
            with self.subTest(options=options):
                self.assertEqual(self.requete(donnees | options)[0], 400)
        self.popen.assert_not_called()

    def test_circuits_supplementaires(self):
        for piste, nom in (("blocus_2", "Le Blocus 2"), ("googoo", "Circuit GooGoo"), ("hmigo", "Maison de Hmigo"), ("alpinus", "Club Alpinus")):
            with self.subTest(piste=piste):
                code, entree = self.course(piste=piste)
                self.assertEqual((code, entree["piste_id"], entree["arene"]), (201, piste, nom))
                commande, = self.popen.call_args.args
                self.assertEqual(commande[commande.index("--piste") + 1], f"res://modes/course/{piste}/{piste}.tscn")

    def test_annuaire_bataille(self):
        lobby.lancer_officiel()
        officiel = self.requete()[1][0]
        self.assertEqual((officiel["mode"], officiel["arene_id"], officiel["adresse"]), ("Bataille", "palais", lobby.URL))
        commande, = self.popen.call_args.args
        self.assertEqual(commande[commande.index("--arene") + 1], "palais")
        for option in ("--mode", "--piste", "--cylindree", "--attendre-humain"):
            self.assertNotIn(option, commande)
        donnees = dict(nom="Arène", mode="Bataille", max=2, arene="palais")
        self.assertEqual(self.requete(donnees)[0], 503)
        self.officiel.write_text(json.dumps({"arenes_disponibles": {"palais": "Palais d'injustice", "essai": "Arène d'essai", "docks": "Docks"}}))
        self.assertEqual(self.requete(donnees | {"arene": "voie_lardon"})[0], 400)
        for ancien in ("essai", "Arène d’essai"):
            self.assertEqual(self.requete(donnees | {"arene": ancien})[0], 400)
        code, entree = self.requete(donnees)
        self.assertEqual(code, 201)
        self.assertEqual((entree["mode"], entree["arene_id"], entree["arene"]), ("Bataille", "palais", "Palais d'injustice"))
        self.assertNotIn("piste_id", entree)
        self.assertNotIn("cylindree", entree)
        lobby.salons[9101]["statut"].write_text(json.dumps(dict(horodatage=time.time(), joueurs=1, etat="attente",
                                                               arene="Docks")))
        self.assertEqual(self.requete()[1][1]["arene"], "Docks")

    def test_validations_communes(self):
        for options in ({"max": 9}, {"bots": 8}, {"bots_niveau": "expert"}, {"objets": []},
                        {"pilotes_uniques": 1}, {"mot_de_passe": "a" * 129}, {"mode": "course"}):
            with self.subTest(options=options):
                self.assertEqual(self.course(**options)[0], 400)
        self.popen.assert_not_called()

    def test_limites_communes(self):
        with patch.object(lobby, "LIMITE", 1):
            self.assertEqual(self.course()[0], 201)
            self.assertEqual(self.course()[0], 409)
        for _ in range(4):
            self.assertEqual(self.course()[0], 201)
        self.assertEqual(self.course()[0], 429)


if __name__ == "__main__":
    unittest.main()
