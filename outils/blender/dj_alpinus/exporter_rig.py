"""Réexporter les retouches du .blend sans modifier la source ni les anciens modèles."""

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "remy_dj"))
from export_glb import exporter

exporter("dj_alpinus", "Alpinus")
