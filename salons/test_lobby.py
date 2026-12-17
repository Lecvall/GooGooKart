"""Vérifie les contrats HTTP du lobby sans lancer de processus Godot."""
import base64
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

        def envoyer(piste, cc=1000, jeton=lobby.JETON, *, nouveau=False):
            donnees = dict(victoire_or=True, piste=piste, cylindree=cc, pseudo="usurpateur", preuve=preuve)
            self.connexion.request("POST", "/interne/speedrun", json.dumps(donnees),
                                   {"Content-Type": "application/json", "Authorization": "Bearer " + jeton})
            reponse = self.connexion.getresponse()
            corps = reponse.read()
            if reponse.status == 200:
                self.assertIs(json.loads(corps)["nouveau_deblocage"], nouveau)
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
        circuits = list(lobby.CIRCUITS_DEFI)
        for n, piste in enumerate(circuits, 1):
            self.assertEqual(envoyer(piste, nouveau=n == len(circuits)), 200)
            self.assertEqual(envoyer(piste), 200)
            lobby.initialiser()
            self.assertEqual(lire(), dict(circuits=circuits[:n], total=len(circuits), debloque=n == len(circuits)))
        self.assertEqual(envoyer(circuits[0]), 200)
        self.assertFalse(lobby.progression("zoé")["debloque"])
        resultat = self.api("GET", "/api/classement?piste=googoo&cylindree=300", jeton=session)[1]
        self.assertEqual(resultat["personnel"]["temps"], 12345)

    def test_medailles_et_livrees(self):
        session = self.inscrire()
        preuve = self.preuve(session)
        progres = "/api/or?medailles=1"
        self.assertEqual(self.api("GET", progres)[0], 401)
        adresse = "/interne/speedrun"
        victoire = dict(preuve=preuve, piste="empire", cylindree=1000, victoires=["diamant", "argent"])
        self.assertEqual(self.api("POST", adresse, victoire, session)[0], 403)
        self.assertEqual(self.api("POST", adresse, victoire | {"preuve": ""}, lobby.JETON)[0], 401)
        self.assertEqual(self.api("POST", adresse, victoire | {"cylindree": 500}, lobby.JETON)[0], 400)
        self.assertEqual(self.api("POST", adresse, victoire | {"victoires": ["standard"]}, lobby.JETON)[0], 400)
        self.assertEqual(self.api("POST", adresse, victoire, lobby.JETON)[1]["nouveaux_deblocages"], [])
        self.assertEqual(self.api("POST", adresse, victoire, lobby.JETON)[1]["nouveaux_deblocages"], [])
        initial = self.api("GET", progres, jeton=session)[1]["medailles"]
        self.assertEqual(initial["argent"]["circuits"], ["empire"])
        self.assertEqual(initial["diamant"]["circuits"], ["empire"])
        self.assertEqual(initial["bronze"]["circuits"], [])

        octets = lobby.TRACE_ENTETE + b"\x00" * lobby.TRACE_ECHANTILLON
        record = dict(preuve=preuve, piste="empire", cylindree=1000, pilote="hmigo", passages=[10000],
                      trace=base64.b64encode(octets).decode(), livree="diamant", couleur="ffe264")
        trace = "/api/trace?piste=empire&cylindree=1000&pseudo=Camille&historique=0"
        self.assertEqual(self.api("POST", adresse, record, lobby.JETON)[0], 200)
        resultat = self.api("GET", trace)[1]
        self.assertEqual((resultat["livree"], resultat["couleur"]), ("standard", ""))

        deblocages = []
        for piste in lobby.CIRCUITS_DEFI:
            _, resultat = self.api("POST", adresse, victoire | {"piste": piste, "victoires": ["diamant"]}, lobby.JETON)
            deblocages.extend(resultat["nouveaux_deblocages"])
        self.assertEqual(deblocages, ["diamant"])
        self.assertEqual(self.api("GET", trace)[1]["livree"], "standard")
        self.assertEqual(self.api("POST", adresse, record | {"passages": [9000]}, lobby.JETON)[0], 200)
        self.assertEqual(self.api("GET", trace)[1]["livree"], "diamant")
        progres = self.api("GET", progres, jeton=session)[1]["medailles"]
        self.assertTrue(progres["diamant"]["debloque"])
        self.assertFalse(progres["argent"]["debloque"])
        self.assertFalse(progres["or"]["debloque"])
        self.assertEqual(progres["bronze"]["circuits"], [])

    def test_migration_victoires_et_traces(self):
        session = self.inscrire()
        with comptes.connexion(lobby.BASE, ecriture=True) as db:
            compte_id = db.execute("SELECT id FROM comptes WHERE pseudo='Camille'").fetchone()[0]
            db.execute("DROP TABLE victoires_or")
            db.execute("""CREATE TABLE victoires_or (
                id INTEGER PRIMARY KEY, pseudo TEXT, piste TEXT, date TEXT, compte_id INTEGER REFERENCES comptes(id))""")
            db.execute("CREATE UNIQUE INDEX victoires_or_compte ON victoires_or(compte_id,piste) WHERE compte_id IS NOT NULL")
            db.executemany("INSERT INTO victoires_or(pseudo,piste,date,compte_id) VALUES ('Camille',?,'2026-01-01',?)",
                           [(piste, compte_id) for piste in lobby.DEFIS_OR])
            db.execute("DROP TABLE traces")
            db.execute("CREATE TABLE traces (record_id INTEGER PRIMARY KEY REFERENCES records(id), trace BLOB NOT NULL)")
            record_id = db.execute("""INSERT INTO records(piste,cc,pseudo,pilote,temps,meilleur,passages,date,compte_id)
                VALUES ('empire',1000,'Camille','hmigo',100,100,'[100]','2026-01-01',?)""", (compte_id,)).lastrowid
            octets = lobby.TRACE_ENTETE + b"z" * lobby.TRACE_ECHANTILLON
            db.execute("INSERT INTO traces VALUES (?,?)", (record_id, octets))
        lobby.initialiser()
        lobby.initialiser()
        _, resultat = self.api("GET", "/api/or?medailles=1", jeton=session)
        self.assertEqual(resultat["medailles"]["or"],
                         dict(circuits=list(lobby.DEFIS_OR), total=len(lobby.CIRCUITS_DEFI), debloque=True))
        self.assertFalse(resultat["medailles"]["bronze"]["debloque"])
        self.assertEqual(lobby.trace("empire", 1000, "Camille")["trace"], base64.b64encode(octets).decode())
        with comptes.connexion(lobby.BASE) as db:
            self.assertEqual([tuple(r) for r in db.execute("SELECT medaille,count(*) FROM victoires_or")],
                             [("or", len(lobby.DEFIS_OR))])
            self.assertFalse(db.execute("PRAGMA foreign_key_check").fetchall())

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

    def test_trace(self):
        import base64
        from urllib.parse import quote
        preuve = self.preuve(self.inscrire("Zoé"))
        def trace(n, octet=1):
            return base64.b64encode(lobby.TRACE_ENTETE + bytes([octet]) * (lobby.TRACE_ECHANTILLON * n)).decode()
        def envoyer(passages, valeur=None):
            donnees = dict(piste="googoo", cylindree=1000, pilote="hmigo", passages=passages, preuve=preuve)
            if valeur is not None:
                donnees["trace"] = valeur
            return self.api("POST", "/interne/speedrun", donnees, lobby.JETON)
        def lire(pseudo="Zoé", piste="googoo", cc=1000):
            self.connexion.request("GET", f"/api/trace?piste={piste}&cylindree={cc}&pseudo={quote(pseudo)}")
            reponse = self.connexion.getresponse()
            return reponse.status, json.loads(reponse.read())
        def revue():
            return [e["revue"] for e in lobby.classement("googoo", 1000, "")["top"]]

        # Record sans trace : visible, mais rien à revoir.
        self.assertEqual(envoyer([30000])[0], 200)
        self.assertEqual(revue(), [False])
        self.assertEqual(lire()[0], 404)
        # Une trace invalide ne coûte jamais le record.
        for i, invalide in enumerate((12, "pas du base64!", trace(0), base64.b64encode(b"GT\x02\x03" + bytes(28)).decode(),
                         base64.b64encode(lobby.TRACE_ENTETE + bytes(27)).decode(), trace(lobby.TRACE_MAX + 1))):
            with self.subTest(invalide=str(invalide)[:20]):
                code, resultat = envoyer([29000 - i], invalide)
                self.assertEqual((code, resultat.get("record")), (200, True), resultat)
                self.assertEqual(revue(), [False])
        # Un meilleur temps avec trace : servie publiquement, sans session.
        code, resultat = envoyer([10000, 20000], trace(400, 7))
        self.assertEqual((code, resultat["record"]), (200, True))
        self.assertEqual(revue(), [True])
        code, course = lire()
        self.assertEqual(code, 200)
        self.assertEqual((course["pseudo"], course["pilote"], course["temps"], course["meilleur"], course["passages"],
                          course["piste"], course["cylindree"]), ("Zoé", "hmigo", 20000, 10000, [10000, 20000], "googoo", 1000))
        self.assertEqual(base64.b64decode(course["trace"]), lobby.TRACE_ENTETE + bytes([7]) * (28 * 400))
        # Un temps moins bon ne remplace pas la trace du record.
        self.assertFalse(envoyer([25000], trace(5, 9))[1]["record"])
        self.assertEqual(base64.b64decode(lire()[1]["trace"])[4], 7)
        # La trace maximale (10 min) passe la limite interne, pas la limite publique.
        code, resultat = envoyer([9000], trace(lobby.TRACE_MAX, 3))
        self.assertEqual((code, resultat["record"]), (200, True))
        self.assertEqual(len(base64.b64decode(lire()[1]["trace"])), 4 + 28 * lobby.TRACE_MAX)
        # Un nouveau record sans trace efface l'ancienne, devenue fausse.
        self.assertTrue(envoyer([8000])[1]["record"])
        self.assertEqual((revue(), lire()[0]), ([False], 404))
        for chemin in ("piste=absente&cylindree=1000&pseudo=Zo%C3%A9", "piste=googoo&cylindree=450&pseudo=Zo%C3%A9",
                       "piste=googoo&cylindree=1000", "piste=googoo&cylindree=1000&pseudo=" + "a" * 25):
            self.connexion.request("GET", "/api/trace?" + chemin)
            reponse = self.connexion.getresponse()
            self.assertEqual((reponse.status, reponse.read() != b""), (400, True))
        self.assertEqual(lire("Inconnu")[0], 404)
        # Les routes publiques gardent leur limite de 8 Kio.
        self.connexion.request("POST", "/api/salons", "x" * 9000, {"Content-Type": "application/json"})
        self.assertEqual(self.connexion.getresponse().status, 413)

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
            resultat = lobby.classement("googoo", cc, "Zoé")
            self.assertEqual(resultat["top"][0]["temps"], 12000)
            self.assertIsNone(resultat["personnel"])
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
        for piste, nom in (("blocus_2", "Le Blocus 2"), ("googoo", "Circuit GooGoo"), ("hmigo", "Maison de Hmigo"),
                           ("alpinus", "Club Alpinus"), ("aleatoire", "Le Grand Tirage")):
            with self.subTest(piste=piste):
                code, entree = self.course(piste=piste)
                self.assertEqual((code, entree["piste_id"], entree["arene"]), (201, piste, nom))
                commande, = self.popen.call_args.args
                self.assertEqual(commande[commande.index("--piste") + 1], f"res://modes/course/{piste}/{piste}.tscn")

    def test_grand_tirage_speedrun_et_classement(self):
        code, salon = self.course(piste="aleatoire", speedrun=True, max=1, mot_de_passe="privé")
        self.assertEqual((code, salon["piste_id"], salon["arene"], salon["fantomes"], salon["bots"]),
                         (201, "aleatoire", "Le Grand Tirage", True, 0))
        commande = self.popen.call_args.args[0]
        self.assertEqual(commande[commande.index("--piste") + 1], "res://modes/course/aleatoire/aleatoire.tscn")
        self.assertIn("--speedrun", commande)
        self.assertIn("--fantomes", commande)

        chemin = "/api/classement?piste=aleatoire&cylindree=1000"
        self.assertEqual(self.api("GET", chemin), (200, {"top": [], "personnel": None}))
        session = self.inscrire("Camille")
        preuve = self.preuve(session)
        trace = base64.b64encode(lobby.TRACE_ENTETE + bytes(lobby.TRACE_ECHANTILLON)).decode()
        donnees = dict(piste="aleatoire", pilote="aleatoire", cylindree=1000,
                       preuve=preuve, passages=[10000, 19500, 29500], trace=trace)
        self.assertEqual(self.api("POST", "/interne/speedrun", donnees, lobby.JETON)[0], 200)
        code, classement = self.api("GET", chemin, jeton=session)
        self.assertEqual(code, 200)
        self.assertEqual([(e["pseudo"], e["pilote"], e["rang"], e["temps"], e["revue"]) for e in classement["top"]],
                         [("Camille", "aleatoire", 1, 29500, True)])
        self.assertEqual(classement["personnel"]["temps"], 29500)
        code, course = self.api("GET", chemin.replace("classement", "trace") + "&pseudo=Camille")
        self.assertEqual((code, course["piste"], course["pilote"], course["trace"]),
                         (200, "aleatoire", "aleatoire", trace))
        self.assertEqual(self.api("GET", chemin.replace("aleatoire", "googoo"))[1]["top"], [])
        self.assertEqual(self.api("GET", "/api/or", jeton=session)[1],
                         {"circuits": [], "total": len(lobby.CIRCUITS_DEFI), "debloque": False})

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
