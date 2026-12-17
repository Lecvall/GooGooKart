"""Contrat HTTP du quatuor de fantômes, hors quota et compatible anciens clients."""
from salons import lobby
from salons.test_lobby import ServeurLocal


class Fantomes(ServeurLocal):
    def test_validation(self):
        for invalide in (None, True, False, 1, [], {}, "Or", "cuivre"):
            self.assertEqual(self.course(bot_medaille=invalide)[0], 400)
        for invalide in (None, 1, "true", [], {}):
            self.assertEqual(self.course(fantomes=invalide)[0], 400)
        self.assertEqual(self.course(mode="Bataille", arene="palais", fantomes=True)[0], 400)

    def test_cinq_circuits_et_remplissage(self):
        for piste in lobby.PISTES:
            for bots in (0, 3):
                with self.subTest(piste=piste, bots=bots):
                    lobby.salons.clear()
                    lobby.creations.clear()
                    code, salon = self.course(piste=piste, fantomes=True, bots=bots)
                    self.assertEqual((code, salon["fantomes"], salon["bots"]), (201, True, bots))
                    commande = self.popen.call_args.args[0]
                    self.assertIn("--fantomes", commande)
                    self.assertNotIn("--bot-or", commande)
                    self.assertNotIn("--bot-medaille", commande)
                    self.assertTrue(self.requete()[1][0]["fantomes"])

    def test_anciens_clients_et_priorite_option_globale(self):
        for options, attendu in (({}, False), ({"bot_or": True}, True),
                                 ({"bot_medaille": "argent"}, True), ({"bot_medaille": "bronze"}, True),
                                 ({"bot_medaille": "diamant"}, True),
                                 ({"bot_medaille": "or"}, True), ({"bot_medaille": ""}, False),
                                 ({"fantomes": False, "bot_or": True}, False),
                                 ({"fantomes": False, "bot_medaille": "diamant"}, False),
                                 ({"fantomes": False, "bot_medaille": "argent"}, False)):
            with self.subTest(options=options):
                lobby.salons.clear()
                lobby.creations.clear()
                code, salon = self.course(**options)
                self.assertEqual((code, salon["fantomes"], salon["bot_or"]), (201, attendu, attendu))

    def test_speedrun_force_quatuor_meme_prive_une_place(self):
        for options in ({}, {"fantomes": False}, {"bot_or": False}, {"bot_medaille": ""}, {"bot_medaille": "diamant"}):
            lobby.salons.clear()
            lobby.creations.clear()
            code, salon = self.course(max=1, speedrun=True, mot_de_passe="secret", **options)
            self.assertEqual((code, salon["fantomes"], salon["bots"], salon["max"]), (201, True, 0, 1))
            commande = self.popen.call_args.args[0]
            self.assertIn("--fantomes", commande)
            self.assertIn("--speedrun", commande)
        self.assertEqual(self.course(max=1, speedrun=True, mot_de_passe="secret", bots=1)[0], 400)
