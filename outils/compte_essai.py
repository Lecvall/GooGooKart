"""Client HTTP des comptes de test sur un annuaire temporaire loopback."""
import json
from urllib.request import Request, urlopen


def demander(port, route, donnees=None, jeton=""):
    entetes = {"Content-Type": "application/json"}
    if jeton:
        entetes["Authorization"] = "Bearer " + jeton
    requete = Request(f"http://127.0.0.1:{port}{route}", headers=entetes,
                      data=None if donnees is None else json.dumps(donnees).encode())
    with urlopen(requete, timeout=5) as reponse:
        assert reponse.status == 200
        return json.load(reponse)


def compte(port, pseudo):
    return demander(port, "/api/compte/inscription",
                    {"pseudo": pseudo, "mot_de_passe": "Essai local uniquement 2026"})["jeton"]


def ticket(port, jeton):
    return demander(port, "/api/compte/ticket", {}, jeton)["ticket"]
