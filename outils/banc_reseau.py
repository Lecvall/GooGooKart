"""Client et serveur de test sur loopback. Relais TCP ordonné avec retard de retransmission."""
import argparse
import asyncio
import bisect
import json
import math
import os
import random
import socket
import statistics
import tempfile
import time
from collections import Counter
from contextlib import ExitStack
from pathlib import Path
from subprocess import Popen


class TaillesWebSocket:
    """Histogramme passif des longueurs de messages binaires non fragmentés."""
    def __init__(self):
        self.tampon = bytearray()
        self.http = True
        self.tailles = Counter()

    def lire(self, bloc):
        self.tampon.extend(bloc)
        if self.http:
            fin = self.tampon.find(b"\r\n\r\n")
            if fin < 0:
                return
            del self.tampon[:fin+4]
            self.http = False
        while len(self.tampon) >= 2:
            opcode, longueur = self.tampon[:2]
            taille = longueur & 127
            extension = {126: 2, 127: 8}.get(taille, 0)
            entete = 2 + extension + (4 if longueur & 128 else 0)
            if len(self.tampon) < entete:
                return
            if extension:
                taille = int.from_bytes(self.tampon[2:2+extension], "big")
            if len(self.tampon) < entete + taille:
                return
            if opcode == 0x82:
                self.tailles[taille] += 1
            del self.tampon[:entete+taille]


async def mesurer(args, degrade):
    hasard = random.Random(511)
    octets = [0, 0]
    messages = [TaillesWebSocket(), TaillesWebSocket()]
    retards = [0, 0]
    connexions = []

    async def pont(lecteur, ecrivain, sens):
        file = asyncio.Queue()

        async def lire():
            echeance = 0
            while bloc := await lecteur.read(1460):
                messages[sens].lire(bloc)
                instant = time.monotonic()
                livraison = instant + (.060 if degrade else 0)
                if degrade and hasard.random() < .01:
                    livraison += .120
                    retards[sens] += 1
                echeance = max(echeance, livraison)
                await file.put((echeance, bloc))
            await file.put(None)

        async def ecrire():
            while entree := await file.get():
                echeance, bloc = entree
                await asyncio.sleep(max(0, echeance-time.monotonic()))
                ecrivain.write(bloc)
                await ecrivain.drain()
                octets[sens] += len(bloc)

        await asyncio.gather(lire(), ecrire())

    async def relayer(lecteur, ecrivain):
        amont, retour = await asyncio.open_connection("127.0.0.1", args.port)
        connexions.extend((retour, ecrivain))
        try:
            await asyncio.gather(pont(lecteur, retour, 0), pont(amont, ecrivain, 1))
        except (BrokenPipeError, ConnectionResetError):
            pass
        finally:
            retour.close()
            ecrivain.close()

    with tempfile.TemporaryDirectory() as tmp, ExitStack() as ressources:
        def lancer(nom, *options):
            chemin = Path(tmp)/nom
            log = ressources.enter_context(chemin.open("w"))
            proc = Popen(["nice", "-n", "10", args.godot, "--headless", "--audio-driver", "Dummy",
                          "--path", args.projet, "--", "--journal", "--banc-reseau",
                          *(["--banc-vitesse"] if args.rapide else []), *options], stdout=log, stderr=log,
                         env=dict(os.environ, GOOGOO_PORT=str(args.port), GOOGOO_NOM="Banc privé"))

            def terminer():
                if proc.poll() is None:
                    proc.terminate()
                    proc.wait()

            ressources.callback(terminer)
            return chemin

        async def attendre(chemin, texte):
            for _ in range(150):
                if texte in chemin.read_text():
                    return
                await asyncio.sleep(.1)
            raise RuntimeError(chemin.read_text()[-2000:])

        with socket.socket() as test:
            test.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
            test.bind(("127.0.0.1", args.port))
        serveur = lancer("serveur", "--serveur", "--bots", "7")
        await attendre(serveur, "karts=7")
        relais = await asyncio.start_server(relayer, "127.0.0.1", 0)
        async with relais:
            port = relais.sockets[0].getsockname()[1]
            client = lancer("client", "--rejoindre", f"ws://127.0.0.1:{port}", "--pseudo",
                            "Banc", "--pilote", "0", "--auto-avance")
            await attendre(client, "karts=8")
            debut = time.time()
            initial = octets.copy()
            await asyncio.sleep(args.secondes)
            fin = time.time()
            # Python 3.13 attend aussi les connexions actives dans wait_closed().
            for connexion in connexions:
                connexion.close()

        def relever(chemin):
            donnees = {}
            for ligne in chemin.read_text().splitlines():
                if ligne.startswith("POSITION Bot "):
                    nom, t, x, y, z = ligne[9:].rsplit(" ", 4)
                    t = float(t)
                    if debut <= t <= fin:
                        donnees.setdefault(nom, []).append((t, (float(x), float(y), float(z))))
            return donnees

        verite = relever(serveur)
        erreurs = []
        sauts = 0
        for nom, local in relever(client).items():
            ref = verite[nom]
            temps = [t for t, _ in ref]
            precedent = None
            for t, pos in local:
                i = bisect.bisect_left(temps, t)
                if not 0 < i < len(temps):
                    continue
                ta, a = ref[i-1]
                tb, b = ref[i]
                cible = tuple(x + (y-x)*(t-ta)/(tb-ta) for x, y in zip(a,b))
                erreurs.append(math.dist(cible, pos))
                if precedent and math.dist(pos, precedent[1]) > max(5, 80 * (t - precedent[0])):
                    sauts += 1
                precedent = (t, pos)

        def chiffres(prefixe):
            return [int(l.split()[-1]) for l in client.read_text().splitlines() if l.startswith(prefixe)]
        sync = chiffres("SYNC_BANC ")
        intervalles = sorted((b - a) / 1000 for a, b in zip(sync, sync[1:]))
        erreurs.sort()
        resultat = {
            "degrade": degrade,
            "sync_hz": 1000 / statistics.mean(intervalles),
            "sync_p99_ms": intervalles[int(.99 * len(intervalles))],
            "tir_ms": chiffres("TIR_BANC "),
            "pouvoir_ms": chiffres("POUVOIR_BANC "),
            "echantillons": len(erreurs),
            "sauts_5m": sauts,
            "erreur_moy": statistics.mean(erreurs),
            "erreur_p95": erreurs[int(len(erreurs) * .95)],
            "octets_s": [(b - a) / (fin - debut) for a, b in zip(initial, octets)],
            "messages_frequents": [m.tailles.most_common(3) for m in messages],
            "blocs_retardes": retards,
        }
        if args.rapide:
            mouvement = [tuple(map(float, l.split()[1:])) for l in client.read_text().splitlines()
                         if l.startswith("MOUVEMENT_BANC ") and debut + 3 < float(l.split()[1]) < fin]
            vitesses = [math.dist(a[2:], b[2:]) * 60 / (b[1] - a[1]) for a, b in zip(mouvement, mouvement[1:])
                        if b[1] > a[1]]
            ecarts = sorted(abs(v - 48.0) for v in vitesses)
            resultat.update(vitesse_moy=statistics.mean(vitesses),
                            ecart_vitesse_p95=ecarts[int(len(ecarts) * .95)],
                            pas_max_m=max(math.dist(a[2:], b[2:]) for a, b in zip(mouvement, mouvement[1:])))
        print(json.dumps(resultat), flush=True)


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("projet")
    p.add_argument("--godot", default="godot")
    p.add_argument("--port", type=int, default=9194)
    p.add_argument("--secondes", type=int, default=60)
    p.add_argument("--rapide", action="store_true", help="sept bots sur un cercle à 48 m/s, un client")
    args = p.parse_args()
    for degrade in (False, True):
        asyncio.run(mesurer(args, degrade))
        args.port += 1
