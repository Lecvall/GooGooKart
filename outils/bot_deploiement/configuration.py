"""Configuration locale et fichiers privés du compte du Pi."""
from dataclasses import dataclass
import os
from pathlib import Path
import re
import stat
import tomllib

from artefact import Refus

CONFIG = Path.home() / ".config/googookart-bot"
JEU = Path.home() / "googookart"
DONNEES = Path.home() / ".local/share/googookart-bot"
BASE = Path.home() / ".local/share/googookart/speedrun.sqlite3"


@dataclass(frozen=True)
class Configuration:
    autorises: frozenset
    discord: str
    client_id: str
    installation: int
    cle: Path


def lire_prive(chemin):
    try:
        fd = os.open(chemin, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
    except OSError:
        raise Refus(f"Impossible d’ouvrir le fichier privé {chemin.name}.") from None
    with os.fdopen(fd, "rb") as fichier:
        info = os.fstat(fichier.fileno())
        if not stat.S_ISREG(info.st_mode) or stat.S_IMODE(info.st_mode) != 0o600 or info.st_uid != os.getuid():
            raise Refus(f"Le fichier {chemin.name} doit appartenir au compte du Pi et être en mode 600.")
        return fichier.read(64 * 1024)


def lire_configuration():
    try:
        config = tomllib.loads(lire_prive(CONFIG / "autorises.toml").decode())
        secrets = tomllib.loads(lire_prive(CONFIG / "secrets.toml").decode())
        ids = config["comptes"]
        if not isinstance(ids, list) or not all(type(id_) is int and 0 < id_ < 2**64 for id_ in ids):
            raise ValueError()
        discord, client_id = secrets["discord"], secrets["github_client_id"]
        id_installation = int(secrets["github_installation_id"])
        nom_cle = secrets["github_cle"]
        if (not re.fullmatch(r"[A-Za-z0-9._-]+", discord) or not re.fullmatch(r"[A-Za-z0-9._-]+", client_id)
                or id_installation < 1 or not re.fullmatch(r"[A-Za-z0-9_-]+\.pem", nom_cle)):
            raise ValueError()
    except (KeyError, ValueError, TypeError):
        raise Refus("La configuration locale des comptes ou des identifiants est invalide.") from None
    cle = CONFIG / nom_cle
    lire_prive(cle)
    return Configuration(frozenset(ids), discord, client_id, id_installation, cle)
