#!/usr/bin/env python3
"""Compare Le Grand Tirage et Le Blocus 2 à bord du kart, en natif et en WebGL."""

import argparse
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
import json
import os
from pathlib import Path
import platform
import shutil
import subprocess
import tempfile
import threading
import time


ROOT = Path(__file__).resolve().parents[1]
SCENE = "res://tests/mesure_grand_tirage.tscn"
PISTES = ("blocus_2", "aleatoire")
PREFIXE = "GRAND TIRAGE BANC "
TAILLE = {"width": 1280, "height": 720}


def arguments(piste):
    return ["--solo", "--mode", "course", "--piste", f"res://modes/course/{piste}/{piste}.tscn",
            "--bots", "0", "--balade", "120", "--cylindree", "1000",
            "--qualite", "haute"]


def ecrire(path, donnees):
    path.write_text(json.dumps(donnees, indent=2, ensure_ascii=False) + "\n")


def charge():
    return [round(valeur, 2) for valeur in os.getloadavg()]


def verifier_gpu(resultat):
    renderer = resultat["gpu"].casefold()
    if not renderer or any(soft in renderer for soft in ("llvmpipe", "softpipe", "swiftshader", "software")):
        raise RuntimeError(f"Mesure matérielle impossible avec {resultat['gpu']!r}")


class ServeurLocal(SimpleHTTPRequestHandler):
    def log_message(self, _format, *_arguments):
        pass


class Banc:
    def __init__(self, options, temporaire):
        self.options = options
        self.projet = temporaire / "jeu"
        shutil.copytree(options.source, self.projet, ignore=shutil.ignore_patterns(".godot"))
        self.env = os.environ.copy()
        for variable, nom in (("XDG_DATA_HOME", "data"), ("XDG_CONFIG_HOME", "config"), ("XDG_CACHE_HOME", "cache")):
            self.env[variable] = str(temporaire / nom)
        templates = Path(os.getenv("XDG_DATA_HOME", Path.home() / ".local/share")) / "godot/export_templates"
        if templates.is_dir():
            lien = temporaire / "data/godot/export_templates"
            lien.parent.mkdir(parents=True)
            lien.symlink_to(templates, target_is_directory=True)

    def godot(self, nom, *args, timeout=250, diagnostic=False):
        journal = self.options.sortie / f"{nom}.log"
        with journal.open("w") as sortie:
            commande = [self.options.godot, "--audio-driver", "Dummy", "--path", str(self.projet), *map(str, args)]
            if diagnostic:
                code = self.surveiller(nom, commande, sortie, timeout)
            else:
                code = subprocess.run(commande, env=self.env, stdout=sortie,
                                      stderr=subprocess.STDOUT, timeout=timeout).returncode
        if code:
            raise RuntimeError(f"Godot a quitté avec le code {code}. Voir {journal}.")
        return journal

    def surveiller(self, nom, commande, sortie, timeout):
        env = self.env | {"MESA_SHADER_CACHE_DIR": str(self.projet.parent / f"mesa-{nom}")}
        with subprocess.Popen(commande, env=env, stdout=sortie, stderr=subprocess.STDOUT) as jeu:
            ordonnanceur = Path(f"/proc/{jeu.pid}/schedstat")
            echeance = time.monotonic() + timeout
            with (self.options.sortie / f"{nom}-horloge.tsv").open("w") as sondage:
                print("epoch_ms\tcpu_ns\tattente_cpu_ns\ttranches", file=sondage)
                while jeu.poll() is None:
                    if time.monotonic() >= echeance:
                        jeu.kill()
                        raise TimeoutError(nom)
                    instant = time.time_ns() // 1_000_000
                    try:
                        compteurs = ordonnanceur.read_text().split()
                    except (FileNotFoundError, ProcessLookupError):
                        break
                    print(instant, *compteurs, sep="\t", file=sondage)
                    time.sleep(0.1)
            return jeu.wait()

    def natif(self, piste, diagnostic=False, sans_decor=False):
        nom = f"natif-{piste}" + ("-sans-decor" if sans_decor else "")
        print(nom, flush=True)
        avant = charge()
        captures = []
        if piste == "aleatoire" and not sans_decor and (diagnostic or self.options.captures):
            captures = ["--qa-captures", str(self.options.sortie / "captures")]
        tours = "3" if piste == "aleatoire" and not sans_decor else "2"
        essais = ["--qa-diagnostic", "--qa-tours", tours] if diagnostic else []
        fenetre = ["--position", "80,80", "--disable-vsync"] if diagnostic else []
        if sans_decor:
            essais.append("--qa-sans-decor")
        journal = self.godot(nom, "--resolution", "1280x720", *fenetre, SCENE, "--",
                             *arguments(piste), *captures, *essais, diagnostic=diagnostic)
        lignes = journal.read_text().splitlines()
        paquet = next(ligne[len(PREFIXE):] for ligne in lignes if ligne.startswith(PREFIXE + "{"))
        resultat = json.loads(paquet)
        resultat["charge_avant"], resultat["charge_apres"] = avant, charge()
        ecrire(self.options.sortie / f"{nom}.json", resultat)
        verifier_gpu(resultat)

    def poids_pack(self):
        preset = self.projet / "export_presets.cfg"
        original = preset.read_text()
        section = original.index('[preset.1]\n')
        fin = original.index('[preset.1.options]', section)
        web = original[section:fin]
        poids = {}
        try:
            for nom in ("complet", "sans_grand_tirage"):
                if nom == "sans_grand_tirage":
                    filtres = 'modes/course/aleatoire/*, ui/vitrine/arenes/aleatoire.webp'
                    modifie = web.replace('exclude_filter="', f'exclude_filter="{filtres}, ', 1)
                    preset.write_text(original[:section] + modifie + original[fin:])
                pack = self.options.sortie / f"pack-{nom}.pck"
                self.godot(f"pack-{nom}", "--headless", "--export-pack", "Web", pack)
                poids[nom] = pack.stat().st_size
                pack.unlink()
        finally:
            preset.write_text(original)
        poids["variation_octets"] = poids["complet"] - poids["sans_grand_tirage"]
        ecrire(self.options.sortie / "poids-pack.json", poids)

    def exporter_banc(self):
        # Le banc et sa coquille Web n'entrent jamais dans l'export du dépôt.
        web_scene = "res://web/mesure_grand_tirage.tscn"
        script = self.projet / "tests/mesure_grand_tirage.gd"
        shutil.copyfile(script, self.projet / "web" / script.name)
        scene = self.projet / SCENE.removeprefix("res://")
        (self.projet / "web" / scene.name).write_text(
            scene.read_text().replace("res://tests/mesure_grand_tirage.gd", "res://web/mesure_grand_tirage.gd"))
        config = self.projet / "project.godot"
        original = config.read_text()
        config.write_text(original.replace('run/main_scene="res://bots/demarrage.tscn"', f'run/main_scene="{web_scene}"', 1))
        coquille = self.projet / "web/coquille.html"
        original = coquille.read_text()
        # Sur Emscripten, le pilote Web reste actif et Chromium coupe sa sortie.
        choix = json.dumps({piste: ["--", *arguments(piste)] for piste in PISTES})
        coquille.write_text(original.replace("engine.startGame({", "engine.startGame({\n"
            f"        args: ({choix})[new URLSearchParams(location.search).get('piste')] || [],", 1))
        web = self.projet.parent / "web"
        web.mkdir()
        self.godot("export-banc", "--headless", "--export-release", "Web", web / "index.html")
        return web

    def webgl(self):
        from playwright.sync_api import sync_playwright

        fichiers = self.exporter_banc()
        handler = partial(ServeurLocal, directory=fichiers)
        with ThreadingHTTPServer(("127.0.0.1", 0), handler) as serveur, sync_playwright() as playwright:
            threading.Thread(target=serveur.serve_forever, daemon=True).start()
            origine = f"http://127.0.0.1:{serveur.server_port}"
            navigateur = playwright.chromium.launch(channel="chromium", headless=True, env=self.env,
                args=["--mute-audio", "--enable-gpu", "--use-gl=angle", "--use-angle=gl",
                      "--disable-software-rasterizer"])
            try:
                for piste in PISTES:
                    print(f"WebGL · {piste}", flush=True)
                    avant = charge()
                    contexte = navigateur.new_context(viewport=TAILLE, device_scale_factor=1)
                    contexte.route("**/*", lambda route: route.continue_() if route.request.url.startswith(origine + "/") else route.abort())
                    page = contexte.new_page()
                    page.add_init_script("""
                        addEventListener("error", event => { window.ggkErreur = event.message; });
                        addEventListener("unhandledrejection", event => { window.ggkErreur = String(event.reason); });
                    """)
                    with (self.options.sortie / f"web-{piste}.log").open("w") as journal:
                        page.on("console", lambda message: print(message.type, message.text, file=journal, flush=True))
                        page.on("pageerror", lambda erreur: print(erreur, file=journal, flush=True))
                        page.goto(f"{origine}/index.html?piste={piste}", wait_until="domcontentloaded")
                        if piste == "aleatoire" and self.options.captures:
                            page.wait_for_function("window.ggkZone === 'lagune' || window.ggkMesure || window.ggkErreur",
                                                   timeout=140000)
                            if page.evaluate("window.ggkZone === 'lagune'"):
                                page.screenshot(path=self.options.sortie / "web-lagune.png")
                        page.wait_for_function("window.ggkMesure || window.ggkErreur", timeout=250000)
                        resultat = page.evaluate("window.ggkMesure || { erreur: window.ggkErreur }")
                    contexte.close()
                    if "erreur" in resultat:
                        raise RuntimeError(resultat["erreur"])
                    resultat["navigateur"] = navigateur.version
                    resultat["charge_avant"], resultat["charge_apres"] = avant, charge()
                    ecrire(self.options.sortie / f"web-{piste}.json", resultat)
                    verifier_gpu(resultat)
            finally:
                navigateur.close()
                serveur.shutdown()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, default=ROOT / "goo-goo-kart")
    parser.add_argument("--sortie", type=Path, required=True)
    parser.add_argument("--godot", default="godot")
    parser.add_argument("--captures", action="store_true", help="Enregistrer les vues au premier tour.")
    parser.add_argument("--cible", choices=("natif", "web", "poids", "diagnostic", "tout"), default="tout")
    options = parser.parse_args()
    options.sortie = options.sortie.resolve()
    options.sortie.mkdir(parents=True, exist_ok=True)
    ecrire(options.sortie / "machine.json", {"système": platform.platform(), "cœurs_logiques": os.cpu_count(),
                                          "charge_initiale": charge()})
    with tempfile.TemporaryDirectory(prefix="ggk-mesure-tirage-") as dossier:
        banc = Banc(options, Path(dossier))
        banc.godot("import", "--headless", "--import", timeout=160)
        if options.cible in ("natif", "tout"):
            for piste in PISTES:
                banc.natif(piste)
        if options.cible == "diagnostic":
            banc.natif("aleatoire", diagnostic=True)
            banc.natif("aleatoire", diagnostic=True, sans_decor=True)
            banc.natif("blocus_2", diagnostic=True)
        if options.cible in ("poids", "tout"):
            banc.poids_pack()
        if options.cible in ("web", "tout"):
            banc.webgl()


if __name__ == "__main__":
    main()
