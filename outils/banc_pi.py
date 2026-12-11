"""À lancer sur le Pi avec le projet importé dans un dossier de test privé."""
import argparse
import json
import os
from pathlib import Path
import socket
import time
import subprocess
import tempfile
from contextlib import ExitStack

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("projet", type=Path)
parser.add_argument("--godot", default="godot")
parser.add_argument("--port", type=int, default=9190)
parser.add_argument("--secondes", type=int, default=60)
args = parser.parse_args()
for nombre in (1, 3):
    with ExitStack() as ressources:
        processus = []
        for i in range(nombre):
            port = args.port + i
            with socket.socket() as sonde:
                sonde.bind(("127.0.0.1", port))
            sortie = ressources.enter_context(tempfile.TemporaryFile(mode="w+"))
            env = dict(os.environ, GOOGOO_PORT=str(port), GOOGOO_NOM="Banc privé")
            proc = subprocess.Popen(["nice", "-n", "10", args.godot, "--headless", "--audio-driver",
                                     "Dummy", "--path", args.projet, "--", "--serveur", "--bots",
                                     "7", "--banc-jeu", str(args.secondes)], env=env, stdout=sortie,
                                    stderr=subprocess.STDOUT, start_new_session=True)
            def fermer(p=proc):
                if p.poll() is None:
                    import signal
                    os.killpg(p.pid, signal.SIGTERM)
                    p.wait()
            ressources.callback(fermer)
            processus.append((proc, sortie, time.monotonic()))
        for proc, sortie, debut in processus:
            while True:
                pid, statut, usage = os.wait4(proc.pid, os.WNOHANG)
                if pid:
                    proc.returncode = os.waitstatus_to_exitcode(statut)
                    break
                if time.monotonic() - debut > args.secondes + 40:
                    sortie.seek(0)
                    raise RuntimeError(sortie.read()[-4000:])
                time.sleep(.05)
            sortie.seek(0)
            lignes = sortie.read().splitlines()
            if proc.returncode or not any(l.startswith("BANC_JEU ") for l in lignes):
                raise RuntimeError("\n".join(lignes[-40:]))
            resultat = json.loads(next(l[9:] for l in lignes if l.startswith("BANC_JEU ")))
            cpu = 100 * (usage.ru_utime + usage.ru_stime) / (time.monotonic() - debut)
            print(json.dumps(dict(salons=nombre, cpu=cpu,
                                  ticks=resultat["ticks_ms"])), flush=True)
