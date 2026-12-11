"""Vérifie la fermeture des salons avec une horloge et des processus simulés."""
import importlib.util
import os
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import Mock, patch

os.environ.setdefault("RUNTIME_DIRECTORY", tempfile.gettempdir())
spec = importlib.util.spec_from_file_location("lobby", Path(__file__).resolve().parents[1] / "salons/lobby.py")
lobby = importlib.util.module_from_spec(spec)
spec.loader.exec_module(lobby)


class SalonsVides(unittest.TestCase):
    def test_cycle(self):
        with tempfile.TemporaryDirectory() as dossier:
            def salon(port):
                statut = Path(dossier) / str(port)
                statut.write_text("{}")
                return dict(processus=Mock(poll=Mock(return_value=None)), statut=statut, vide=0)

            vide, occupe, officiel = (salon(p) for p in (9101, 9102, 9080))
            lobby.salons = {9101: vide, 9102: occupe, 9080: officiel}
            joueurs = {id(occupe): 1}
            with patch.object(lobby, "etat", side_effect=lambda s: dict(joueurs=joueurs.get(id(s), 0), bots_presents=7)), patch.object(lobby.time, "monotonic") as heure:
                heure.return_value = 119
                lobby.surveiller_salons()
                self.assertEqual(len(lobby.salons), 3)
                heure.return_value = 120
                lobby.surveiller_salons()
                self.assertNotIn(9101, lobby.salons)
                vide["processus"].terminate.assert_called_once()
                vide["processus"].wait.assert_called_once_with(timeout=5)
                self.assertFalse(vide["statut"].exists())
                self.assertIn(9102, lobby.salons)
                self.assertIn(9080, lobby.salons)
                joueurs.clear()
                heure.return_value = 500
                lobby.surveiller_salons()
                heure.return_value = 619
                lobby.surveiller_salons()
                self.assertIn(9102, lobby.salons)
                occupe["processus"].wait.side_effect = [subprocess.TimeoutExpired("godot", 5), None]
                heure.return_value = 620
                lobby.surveiller_salons()
                self.assertNotIn(9102, lobby.salons)
                occupe["processus"].kill.assert_called_once()
                officiel["processus"].terminate.assert_not_called()


if __name__ == "__main__":
    unittest.main()
