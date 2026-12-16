"""Essais locaux du vrai vhost ; NGINX_TEST_BINARY et module Brotli facultatifs."""
from contextlib import closing
from http.client import HTTPConnection
import json
import os
from pathlib import Path
import socket
import subprocess
import time
import unittest
from unittest.mock import patch

from salons.test_lobby import ServeurLocal, lobby

POPEN_REEL = subprocess.Popen


@unittest.skipUnless(os.getenv("NGINX_TEST_BINARY"), "Définir NGINX_TEST_BINARY pour tester un nginx local.")
class NginxHTTP(ServeurLocal):
    def setUp(self):
        super().setUp()
        with closing(socket.socket()) as reservation:
            reservation.bind(("127.0.0.1", 0))
            self.port_nginx = reservation.getsockname()[1]
        racine = lobby.RACINE
        vhost = Path("salons/googookart.nginx").read_text()
        # Seuls chemins locaux et ports changent ; les gardes HTTPS/IP restent exactes.
        vhost = vhost.replace("listen 80;", f"listen 127.0.0.1:{self.port_nginx};")
        vhost = vhost.replace("listen [::]:80;", "")
        vhost = vhost.replace("/home/tomda/googookart/web", str(racine / "web"))
        vhost = vhost.replace("127.0.0.1:9099", f"127.0.0.1:{self.connexion.port}")
        module = os.getenv("NGINX_TEST_BROTLI_MODULE", "")
        chargement = f"load_module {module};\n" if module else ""
        configuration = chargement + f"""pid {racine}/nginx.pid;
error_log {racine}/erreur.log;
worker_processes 1;
events {{ worker_connections 128; }}
http {{
    access_log off;
    client_body_temp_path {racine}/corps;
    proxy_temp_path {racine}/proxy;
    fastcgi_temp_path {racine}/fastcgi;
    uwsgi_temp_path {racine}/uwsgi;
    scgi_temp_path {racine}/scgi;
    map $http_upgrade $connection_upgrade {{ default upgrade; '' close; }}
    {vhost}
}}
"""
        fichier = racine / "nginx.conf"
        fichier.write_text(configuration)
        binaire = os.environ["NGINX_TEST_BINARY"]
        with patch.object(subprocess, "Popen", POPEN_REEL):
            syntaxe = subprocess.run([binaire, "-p", str(racine), "-c", str(fichier), "-t"], capture_output=True, text=True)
            self.assertEqual(syntaxe.returncode, 0, syntaxe.stderr)
            processus = subprocess.Popen([binaire, "-p", str(racine), "-c", str(fichier), "-g", "daemon off;"],
                                         stdout=subprocess.DEVNULL, stderr=subprocess.PIPE)
        def fermer():
            processus.terminate()
            processus.communicate(timeout=5)
        self.addCleanup(fermer)
        for _ in range(100):
            try:
                with closing(socket.create_connection(("127.0.0.1", self.port_nginx), timeout=.1)):
                    break
            except OSError:
                time.sleep(.01)
        else:
            self.fail("nginx ne démarre pas : " + (racine / "erreur.log").read_text())

    def nginx(self, chemin, *, headers=None, source=None, methode="GET", corps=None):
        entetes = {"Host": "googookart.davidtom.ovh"} | (headers or {})
        with closing(HTTPConnection("127.0.0.1", self.port_nginx, timeout=5,
                                    source_address=(source, 0) if source else None)) as conn:
            conn.request(methode, chemin, body=corps, headers=entetes)
            reponse = conn.getresponse()
            return reponse.status, reponse.read(), dict(reponse.getheaders())

    def test_https_et_routes_internes(self):
        for route in ("/api/salons", "/api/compte/moi", "/api/compte/connexion", "/api/or", "/api/classement", "/api/trace"):
            code, corps, _ = self.nginx(route)
            self.assertEqual(code, 403)
            self.assertEqual(json.loads(corps), {"erreur": "HTTPS requis."})
        self.assertEqual(self.nginx("/api/salons", headers={"X-Forwarded-Proto": "https"})[0], 200)
        for route in ("/interne/identite", "/interne/reference", "/interne/speedrun", "/interne/autre"):
            self.assertEqual(self.nginx(route, headers={"X-Forwarded-Proto": "https", "Authorization": "Bearer " + lobby.JETON})[0], 404)
        # Une adresse réseau locale simule un client direct, même avec les en-têtes du tunnel.
        with closing(socket.socket(socket.AF_INET, socket.SOCK_DGRAM)) as choix:
            choix.connect(("192.0.2.1", 9))
            adresse = choix.getsockname()[0]
        if not adresse.startswith("127."):
            self.assertEqual(self.nginx("/api/salons", source=adresse,
                headers={"X-Forwarded-Proto": "https", "CF-Connecting-IP": "198.51.100.1"})[0], 403)

    def test_cookie_json_et_ip_non_usurpable(self):
        headers = {"X-Forwarded-Proto": "https", "CF-Connecting-IP": "198.51.100.1",
                   "X-Adresse-Joueur": "203.0.113.1", "Content-Type": "application/json", "X-GGK-Web": "1",
                   "Origin": "https://googookart.davidtom.ovh"}
        code, corps, entetes = self.nginx("/api/compte/inscription", headers=headers, methode="POST",
                                         corps=json.dumps({"pseudo": "Camille", "mot_de_passe": "mon secret assez long"}))
        self.assertEqual(code, 200, corps)
        self.assertNotIn("jeton", json.loads(corps))
        self.assertIn("HttpOnly", entetes["Set-Cookie"])
        self.assertIn(("ip", "198.51.100.1"), lobby.comptes.tentatives)
        self.assertNotIn(("ip", "203.0.113.1"), lobby.comptes.tentatives)
        code, corps, _ = self.nginx("/api/compte/connexion", headers=headers, methode="POST", corps="x" * 8193)
        self.assertEqual(code, 413)
        self.assertIn("erreur", json.loads(corps))
        self.assertFalse((lobby.RACINE / "logs/access.log").exists())

    def test_quota_nginx_repond_json(self):
        refus = []
        for _ in range(50):
            code, corps, entetes = self.nginx("/api/salons", headers={"X-Forwarded-Proto": "https"})
            self.assertIn("Strict-Transport-Security", entetes)
            if code == 429:
                refus.append(json.loads(corps))
            else:
                self.assertEqual(code, 200)
        self.assertTrue(refus)
        self.assertTrue(all("erreur" in r for r in refus))


if __name__ == "__main__":
    unittest.main()
