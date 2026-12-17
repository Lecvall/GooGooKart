"""Vrai Chromium, origine officielle interceptée entièrement vers le backend local."""
import importlib.util
import os
import subprocess
import unittest
from unittest.mock import patch
from urllib.parse import urlsplit

from salons.test_lobby import ServeurLocal, lobby

POPEN_REEL = subprocess.Popen
ORIGINE = "https://googookart.davidtom.ovh"


@unittest.skipUnless(os.getenv("GGK_BROWSER_TESTS") == "1" and importlib.util.find_spec("playwright"),
                     "Définir GGK_BROWSER_TESTS=1 avec Playwright et Chromium locaux.")
class CookieNavigateur(ServeurLocal):
    def test_cookie_sur_rechargement_et_reouverture(self):
        from playwright.sync_api import sync_playwright
        lobby.classement("googoo", 300, "Camille", {"pilote": "hmigo", "passages": [100]})
        lobby.initialiser()
        requetes = []
        def rediriger(route):
            requete = route.request
            url = urlsplit(requete.url)
            if url.scheme != "https" or url.netloc != "googookart.davidtom.ovh":
                route.abort()
            elif url.path == "/":
                route.fulfill(content_type="text/html", body="<!doctype html><title>Essai local compte</title>")
            elif url.path.startswith("/api/"):
                headers = requete.all_headers()
                requetes.append((requete.method, url.path, headers.get("origin"), "cookie" in headers))
                reponse = route.fetch(url=f"http://127.0.0.1:{self.connexion.port}{url.path}", headers=headers)
                route.fulfill(response=reponse)
            else:
                route.abort()

        def appeler(page, chemin, donnees=None):
            return page.evaluate("""async ({chemin, donnees}) => {
                const options = {headers: {'X-GGK-Web': '1'}, credentials: 'same-origin'};
                if (donnees !== null) {
                    options.method = 'POST';
                    options.headers['Content-Type'] = 'application/json';
                    options.body = JSON.stringify(donnees);
                }
                const r = await fetch(chemin, options);
                return {code: r.status, donnees: await r.json()};
            }""", {"chemin": chemin, "donnees": donnees})

        # Le support HTTP simule seulement les démarrages Godot ; le navigateur est réel.
        with patch.object(subprocess, "Popen", POPEN_REEL), sync_playwright() as p:
            navigateur = p.chromium.launch(headless=True, args=["--mute-audio"])
            try:
                contexte = navigateur.new_context(service_workers="block")
                contexte.route("**/*", rediriger)
                page = contexte.new_page()
                page.goto(ORIGINE)
                resultat = appeler(page, "/api/compte/inscription",
                                   {"pseudo": "Camille", "mot_de_passe": "mon secret assez long"})
                self.assertEqual(resultat["code"], 200, resultat)
                self.assertNotIn("jeton", resultat["donnees"])
                cookies = contexte.cookies([ORIGINE])
                self.assertEqual(len(cookies), 1)
                self.assertEqual(cookies[0]["name"], "__Host-ggk")
                self.assertTrue(cookies[0]["httpOnly"])
                self.assertTrue(cookies[0]["secure"])
                self.assertEqual(cookies[0]["sameSite"], "Strict")
                self.assertNotIn("__Host-ggk", page.evaluate("document.cookie"))
                page.reload()
                self.assertEqual(appeler(page, "/api/compte/moi"), resultat)
                self.assertIn(("GET", "/api/compte/moi", None, True), requetes)
                # La jarre persistante est transférée en mémoire, sans fichier secret.
                stockage = contexte.storage_state()
                contexte.close()
                contexte = navigateur.new_context(service_workers="block", storage_state=stockage)
                contexte.route("**/*", rediriger)
                page = contexte.new_page()
                page.goto(ORIGINE)
                self.assertEqual(appeler(page, "/api/compte/moi"), resultat)
                self.assertEqual(appeler(page, "/api/compte/ticket", {})["code"], 200)
                self.assertEqual(appeler(page, "/api/compte/deconnexion", {})["code"], 200)
                self.assertFalse(contexte.cookies([ORIGINE]))
                self.assertEqual(appeler(page, "/api/compte/moi")["code"], 401)
                contexte.close()
            finally:
                navigateur.close()


if __name__ == "__main__":
    unittest.main()
