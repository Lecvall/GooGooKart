#!/usr/bin/env python3
"""Capture le véritable banc Godot Web déjà ouvert dans un onglet Chromium Orca.

python3 goo-goo-kart/tests/valider_livrees_chromium.py --page ID --captures DOSSIER
Le serveur et l'export doivent être locaux ; voir captures/livrees-medailles/RAPPORT.md.
"""
import argparse
import json
from pathlib import Path
import shutil
import subprocess


def main():
    args = argparse.ArgumentParser()
    args.add_argument("--page", required=True)
    args.add_argument("--captures", type=Path, required=True)
    options = args.parse_args()
    options.captures.mkdir(parents=True, exist_ok=True)

    def cli(*arguments):
        run = subprocess.run(["orca-ide", *arguments, "--page", options.page, "--json"],
                             check=True, text=True, capture_output=True, timeout=60)
        result = json.loads(run.stdout)
        if not result.get("ok"):
            raise RuntimeError(result)
        return result["result"]

    def evaluate(expression):
        result = cli("eval", "--expression", expression)["result"]
        return json.loads(result) if isinstance(result, str) else result

    stages = ["comparatif", "argent", "bronze", "diamant", "superposition", "distance", "axe_camera"]
    results = []
    for index, stage in enumerate(stages, start=1):
        if index != 1:
            cli("eval", "--expression", f"window.ggkVue({json.dumps(stage)}); true")
        expression = """new Promise(resolve => {
            const start = Date.now();
            const tick = setInterval(() => {
                const state = window.ggkResultat;
                if (state?.pret && state.vue === STAGE) {clearInterval(tick); resolve(state);}
                else if (Date.now() - start > 30000) {clearInterval(tick);resolve({delai:true,etat:state});}
            }, 100);
        })""".replace("STAGE", json.dumps(stage))
        state = evaluate(expression)
        assert state.get("pret") and state.get("vue") == stage, state
        assert state["web"] and state["joueur_opaque"] and not state["erreurs"], state
        assert state["noms"] == ["Bot or · Fantôme", "Bot argent · Fantôme", "Bot bronze · Fantôme", "Bot diamant · Fantôme"], state
        near = stage in ("superposition", "axe_camera")
        assert all(alpha <= .05 if near else abs(alpha - .78) < .001 for alpha in state["alphas"]), state
        screenshot = cli("screenshot")
        target = options.captures / f"{index:02d}-{stage}.png"
        shutil.copyfile(screenshot["path"], target)
        results.append(state | {"capture": target.name})
        print(stage, "OK", state["alphas"], flush=True)

    metadata = evaluate("""(() => {
        const gl = document.querySelector('canvas').getContext('webgl2');
        return {agent:navigator.userAgent, webgl:gl.getParameter(gl.VERSION),
            gl_error:gl.getError(), taille:[innerWidth,innerHeight],
            local:location.origin,crossOriginIsolated};
    })()""")
    assert metadata["gl_error"] == 0 and "Chromium" in metadata["webgl"], metadata
    console = cli("console", "--limit", "200")
    network = cli("network", "--limit", "200")
    for name, value in [("resultats.json", {"environnement": metadata, "vues": results}),
                        ("console.json", console), ("reseau.json", network)]:
        (options.captures / name).write_text(json.dumps(value, ensure_ascii=False, indent=2) + "\n")
    errors = [entry for entry in console.get("entries", []) if entry.get("level") == "error"]
    assert not errors, errors
    print("CHROMIUM WEBGL : 7 vues validées, aucun échec, aucune erreur console/shader.", flush=True)


if __name__ == "__main__":
    main()
