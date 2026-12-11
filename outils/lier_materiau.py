"""Relie les matériaux de GLB à des ressources Godot de l'arène.

Les pièces exportées de Blender portent un matériau à couleurs de sommets
(« Peinture mate » aux Docks, « Pigments » à la Mine, « Palette » au Lac...).
Godot l'importerait sans ces couleurs : ce script indique, dans les fichiers
.import, d'utiliser à la place le matériau partagé de l'arène.

Depuis la racine du dépôt, après un premier import des GLB par Godot :
    python3 outils/lier_materiau.py "Peinture mate=res://arenes/docks/peinture.tres" \\
        -- goo-goo-kart/assets/arenes/docks/*.glb
Plusieurs liens « nom=ressource » peuvent précéder « -- ». Le script retire
l'import en cache : relancer ensuite godot --headless --path goo-goo-kart --import
(ou rouvrir l'éditeur).
"""
import re
import sys
from pathlib import Path

ENTREE = re.compile(r'"([^"]+)": \{[^{}]*?"use_external/path": "([^"]+)"[^{}]*\}')


def bloc(texte):
    """Valeur complète de _subresources, sur une ou plusieurs lignes."""
    debut = texte.find("\n_subresources=")
    if debut < 0:
        return None
    debut += len("\n_subresources=")
    profondeur, chaine = 0, False
    for i in range(debut, len(texte)):
        c = texte[i]
        if c == '"' and texte[i - 1] != "\\":
            chaine = not chaine
        elif not chaine and c in "{}":
            profondeur += 1 if c == "{" else -1
            if profondeur == 0:
                return texte[debut:i + 1]
    return None


def lier(glb, liens):
    fichier = Path(str(glb) + ".import")
    if not fichier.exists():
        print(f"{fichier} absent : ouvrir le projet dans Godot pour importer le GLB d'abord.")
        return False
    texte = fichier.read_text()
    actuel = bloc(texte)
    if actuel is None:
        print(f"{fichier} : pas de _subresources, fichier d'import inattendu.")
        return False
    reste = re.sub(r'"materials"\s*:\s*\{(?:[^{}]|\{[^{}]*\})*\}', "", actuel)
    if re.search(r'"\w+"\s*:', reste):
        print(f"{fichier} : _subresources personnalisé au-delà des matériaux, à régler dans l'import avancé de Godot.")
        return False
    materiaux = dict(ENTREE.findall(actuel))
    materiaux.update(liens)
    entrees = ", ".join(f'"{nom}": {{"use_external/enabled": true, "use_external/path": "{chemin}"}}'
                        for nom, chemin in sorted(materiaux.items()))
    fichier.write_text(texte.replace("_subresources=" + actuel, f'_subresources={{"materials": {{{entrees}}}}}'))
    # Godot ne relit pas toujours un .import modifié : sans import en cache, il réimporte.
    cache = re.search(r'^path="res://(\.godot/imported/[^"]+)\.scn"$', texte, re.M)
    projet = next(p for p in fichier.resolve().parents if (p / "project.godot").exists())
    if cache:
        for extension in (".scn", ".md5"):
            (projet / (cache.group(1) + extension)).unlink(missing_ok=True)
    return True


if __name__ == "__main__":
    if "--" not in sys.argv[1:]:
        sys.exit(__doc__)
    separation = sys.argv.index("--")
    liens = dict(lien.split("=", 1) for lien in sys.argv[1:separation])
    glbs = sys.argv[separation + 1:]
    print(f"{sum(lier(Path(g), liens) for g in glbs)} fichier(s) relié(s) : "
          + ", ".join(f"{nom} → {chemin}" for nom, chemin in liens.items()))
