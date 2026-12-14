"""Studio de sons local pour GooGooKart."""
import argparse
import io
import json
import os
import re
import shutil
import tempfile
import threading
import unicodedata
import wave
import webbrowser
import zipfile
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import parse_qs, urlsplit

HERE = Path(__file__).resolve().parent
GAME = HERE.parents[1] / "goo-goo-kart"
DEFAULT = GAME / "sons/enregistrements"
URL = "http://localhost:8765"
LIMIT = 16 * 1024 * 1024
QUOTA = 512 * 1024 * 1024
LOCK = threading.Lock()
STATIC = {
    "/": (HERE / "index.html", "text/html; charset=utf-8"),
    "/studio.css": (HERE / "studio.css", "text/css"),
    "/studio.js": (HERE / "studio.js", "text/javascript"),
    "/micro.js": (HERE / "micro.js", "text/javascript"),
    "/nunito.ttf": (GAME / "ui/polices/Nunito-Italic.ttf", "font/ttf"),
}


def sounds(folder):
    return [p for p in folder.iterdir() if not p.name.startswith(".")
            and p.suffix.lower() in (".wav", ".ogg")
            and not p.is_symlink() and p.is_file()]


def check_name(name):
    if not name or name.startswith(".") or any(c in name for c in "/\\\0"):
        raise ValueError("Nom de fichier interdit.")


def slug(name):
    check_name(name)
    name = name.lower().replace("œ", "oe").replace("æ", "ae")
    name = unicodedata.normalize("NFKD", name).encode("ascii", "ignore").decode()
    name = re.sub("[^a-z0-9]+", "-", name)[:100].strip("-")
    if not name:
        raise ValueError("Ajoute une lettre ou un chiffre au nom.")
    return name


def existing(folder, name):
    check_name(name)
    path = folder / name
    if path.suffix.lower() not in (".wav", ".ogg") or path.is_symlink() or not path.is_file():
        raise FileNotFoundError
    return path


def publish(source, folder, base, ext):
    # Le lien publie un fichier complet et échoue si le nom est déjà pris.
    number = 1
    while True:
        target = folder / (base + (f"-{number}" if number > 1 else "") + ext)
        if source == target:
            return target.name
        try:
            os.link(source, target, follow_symlinks=False)
            return target.name
        except FileExistsError:
            number += 1


def save(folder, name, data):
    base = slug(name)
    try:
        with wave.open(io.BytesIO(data)) as audio:
            frames = audio.getnframes()
            if (audio.getnchannels() != 1 or audio.getsampwidth() != 2
                    or not 8000 <= audio.getframerate() <= 96000
                    or not frames or len(audio.readframes(frames)) != 2 * frames):
                raise wave.Error
    except (wave.Error, EOFError, RuntimeError, OverflowError):
        raise ValueError("Un WAV PCM mono 16 bits valide est requis.") from None
    with tempfile.NamedTemporaryFile(dir=folder) as temp:
        temp.write(data)
        temp.flush()
        return publish(Path(temp.name), folder, base, ".wav")


class Studio(BaseHTTPRequestHandler):
    def archive(self, folder):
        # Construire sur disque et libérer le verrou avant le téléchargement.
        with tempfile.TemporaryFile() as output:
            with LOCK, zipfile.ZipFile(output, "w") as archive:
                for path in sounds(folder):
                    archive.write(path, path.name)
            self.send_response(200)
            self.send_header("Content-Type", "application/zip")
            self.send_header("Content-Disposition", 'attachment; filename="GooGooKart-sons.zip"')
            self.send_header("Cache-Control", "private, no-store")
            self.send_header("Content-Length", str(output.tell()))
            self.end_headers()
            output.seek(0)
            shutil.copyfileobj(output, self.wfile)

    def respond(self, status, data, mime="application/json"):
        if mime == "application/json":
            data = json.dumps(data).encode()
        self.send_response(status)
        self.send_header("Content-Type", mime)
        self.send_header("Content-Length", str(len(data)))
        self.send_header("Cache-Control", "no-store")
        self.send_header("X-Content-Type-Options", "nosniff")
        self.send_header("Content-Security-Policy",
                         "default-src 'self'; media-src 'self' blob:; frame-ancestors 'none'")
        self.end_headers()
        self.wfile.write(data)

    def handle_request(self):
        host = self.headers.get("Host")
        if self.server.pi:
            hosts = ("googookart.davidtom.ovh",)
            origin = "https://googookart.davidtom.ovh"
        else:
            hosts = ("localhost:8765", "127.0.0.1:8765")
            origin = f"http://{host}"
        if host not in hosts or self.headers.get("Origin", origin) != origin:
            return self.respond(403, "Origine refusée.")
        try:
            url = urlsplit(self.path)
            params = parse_qs(url.query)
            name = params.get("nom", [""])[0]
            folder = self.server.folder
            if self.command == "GET":
                if url.path in STATIC:
                    path, mime = STATIC[url.path]
                    return self.respond(200, path.read_bytes(), mime)
                if url.path == "/sons.zip":
                    return self.archive(folder)
                if url.path == "/sons":
                    with LOCK:
                        files = sounds(folder)
                        files.sort(key=lambda p: p.stat().st_mtime_ns, reverse=True)
                    return self.respond(200, dict(dossier=folder.name if self.server.pi else str(folder),
                                                  sons=[p.name for p in files]))
                if url.path == "/audio":
                    with LOCK:
                        path = existing(folder, name)
                        if path.stat().st_size > LIMIT:
                            return self.respond(413, "Fichier trop volumineux.")
                        data = path.read_bytes()
                    return self.respond(200, data, "audio/" + path.suffix[1:].lower())
            elif self.headers.get("X-Studio") != "1":
                return self.respond(403, "Requête refusée.")
            elif url.path == "/enregistrer":
                size = int(self.headers.get("Content-Length", 0))
                if not 0 < size <= LIMIT:
                    return self.respond(413, "Taille maximale de 16 Mio.")
                data = self.rfile.read(size)
                with LOCK:
                    if self.server.pi and sum(p.stat().st_size for p in sounds(folder)) + size > QUOTA:
                        return self.respond(507, "Quota de 512 Mio atteint. Télécharge puis supprime des sons.")
                    result = save(folder, name, data)
                return self.respond(201, result)
            elif url.path in ("/renommer", "/supprimer"):
                with LOCK:
                    source = existing(folder, name)
                    result = None
                    if url.path == "/renommer":
                        base = slug(params.get("nouveau", [""])[0])
                        result = publish(source, folder, base, source.suffix)
                    if result != source.name:
                        source.unlink()
                return self.respond(200, result)
            self.respond(404, "Adresse inconnue.")
        except FileNotFoundError:
            self.respond(404, "Fichier introuvable.")
        except ValueError as error:
            self.respond(400, str(error))
        except OSError:
            self.respond(500, "Impossible d’accéder au dossier. Vérifie les droits et l’espace libre.")

    do_GET = do_POST = handle_request


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--dossier", type=Path, default=DEFAULT)
    parser.add_argument("--sans-navigateur", action="store_true")
    parser.add_argument("--pi", action="store_true", help="Derrière le proxy authentifié du Pi")
    args = parser.parse_args()
    folder = args.dossier.expanduser().resolve()
    folder.mkdir(parents=True, exist_ok=True)
    if args.pi:
        STATIC["/nunito.ttf"] = (HERE / "Nunito-Italic.ttf", "font/ttf")
    with ThreadingHTTPServer(("127.0.0.1", 8765), Studio) as server:
        server.folder = folder
        server.pi = args.pi
        print(f"{URL} → {folder}", flush=True)
        if not args.sans_navigateur:
            webbrowser.open(URL)
        try:
            server.serve_forever()
        except KeyboardInterrupt:
            pass
