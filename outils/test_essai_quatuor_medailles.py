"""Garde-fous du catalogue final et des échecs du banc quatuor."""
import copy
import json
from pathlib import Path
import unittest
from unittest.mock import patch

import essai_quatuor_medailles as banc


def catalogue():
    return [{"piste": p, "cc": 1000, "reel": True, "relance": False,
             "valide": True, "code": 0,
             "chronos": {m: {"ms": 60000 + i * 10000} for i, m in enumerate(banc.MEDAILLES)}}
            for p in banc.PISTES]


class References(unittest.TestCase):
    def test_exactement_vingt_et_seulement_premiers_departs_reels(self):
        bilans = catalogue()
        autres = copy.deepcopy(bilans)
        for b in autres:
            b["relance"] = True
            b["chronos"]["diamant"]["ms"] = 1
        references = banc.extraire_references(bilans + autres)["references_ms"]
        self.assertEqual(sum(len(pistes) for pistes in references.values()), 20)
        self.assertEqual(references["diamant"]["googoo"], 60000)

    def test_extraire_grand_tirage_seul_preserve_defaut_historique(self):
        grand = copy.deepcopy(catalogue()[0])
        grand["piste"] = "aleatoire"
        resultat = banc.extraire_references([grand], ("aleatoire",))["references_ms"]
        self.assertEqual(sum(len(pistes) for pistes in resultat.values()), 4)
        self.assertEqual(set(resultat["diamant"]), {"aleatoire"})
        historique = banc.extraire_references(catalogue() + [grand])["references_ms"]
        self.assertEqual(sum(len(pistes) for pistes in historique.values()), 20)
        self.assertNotIn("aleatoire", historique["diamant"])

    def test_refuse_simulation_et_cylindree_incorrecte(self):
        for cle, valeur in (("reel", False), ("cc", 500), ("relance", True)):
            with self.subTest(cle=cle):
                bilans = catalogue()
                bilans[0][cle] = valeur
                with self.assertRaises(ValueError):
                    banc.extraire_references(bilans)

    def test_refuse_absence_doublon_et_echec(self):
        for mutation in (lambda b: b.pop(), lambda b: b.append(copy.deepcopy(b[0])),
                         lambda b: b[0].update(valide=False), lambda b: b[0].update(code=124)):
            with self.subTest(mutation=mutation):
                bilans = catalogue()
                mutation(bilans)
                with self.assertRaises(ValueError):
                    banc.extraire_references(bilans)

    def test_refuse_arrivee_absente_et_ordre_inverse_meme_si_valide(self):
        bilans = catalogue()
        del bilans[0]["chronos"]["bronze"]
        with self.assertRaises(ValueError):
            banc.extraire_references(bilans)
        for valeur in (70000, 80000, 0, True, float("inf"), 60000.5):
            bilans = catalogue()
            bilans[0]["chronos"]["diamant"]["ms"] = valeur
            with self.assertRaises(ValueError):
                banc.extraire_references(bilans)


class Resultats(unittest.TestCase):
    def bilan(self, texte, code=0):
        return banc.lire_bilan(texte, code, "googoo", 1000, "initial", False)

    def test_erreur_moteur_ne_devient_pas_succes(self):
        texte = 'QUATUOR {"valide":true,"erreurs":[]}\nSCRIPT ERROR: arrêt'
        self.assertFalse(self.bilan(texte)["valide"])
        self.assertFalse(self.bilan('QUATUOR {"valide":true,"erreurs":[]}', 124)["valide"])

    def test_absence_ou_json_invalide_reste_echec(self):
        for texte in ("", "QUATUOR {", "QUATUOR []"):
            with self.subTest(texte=texte):
                self.assertFalse(self.bilan(texte)["valide"])

    def test_inversion_et_ecarts_conserves(self):
        donnees = {"valide": False, "erreurs": ["ordre inversé: diamant >= or"],
                   "ecarts": [{"delta_ms": -1000}], "chronos": {"diamant": {"ms": 61000}}}
        bilan = self.bilan("QUATUOR " + json.dumps(donnees), 1)
        self.assertEqual(bilan["ecarts"], donnees["ecarts"])
        self.assertEqual(bilan["chronos"], donnees["chronos"])
        self.assertIn(donnees["erreurs"][0], bilan["erreurs"])


class Execution(unittest.TestCase):
    def test_audio_dummy_avant_separateur_et_chrono_reel_sans_acceleration(self):
        for reel in (False, True):
            cmd = banc.commande_mesure("godot", Path("/copie"), "hmigo", 500, "relance", reel)
            self.assertLess(cmd.index("--audio-driver"), cmd.index("--"))
            self.assertEqual(cmd[cmd.index("--audio-driver") + 1], "Dummy")
            self.assertEqual("--fixed-fps" in cmd, not reel)
            self.assertIn("--relance-quatuor", cmd)
            self.assertIn("--speedrun", cmd)
            self.assertNotIn("--ecrire-table", cmd)

    def test_isolation_secret_et_profils(self):
        import tempfile
        with tempfile.TemporaryDirectory() as tmp:
            with patch.dict("os.environ", {"GOOGOO_SPEEDRUN": "secret", "GOOGOO_SECRET_CLIENT": "secret"}):
                env = banc.environnement(Path(tmp))
            self.assertEqual(env["GOOGOO_SPEEDRUN"], "")
            self.assertEqual(env["GOOGOO_SECRET_CLIENT"], "")
            self.assertEqual(env["GOOGOO_PORT_ANNUAIRE"], "9")
            self.assertTrue(env["XDG_DATA_HOME"].startswith(tmp))
            self.assertTrue(env["XDG_CONFIG_HOME"].startswith(tmp))
            self.assertTrue(env["XDG_CACHE_HOME"].startswith(tmp))


if __name__ == "__main__":
    unittest.main()
