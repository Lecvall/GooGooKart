"""Compose les portraits de jeu et la planche comparative après la capture studio."""

from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[3]
CAP = ROOT / "captures/persos/vinaigre"
GAME = ROOT / "goo-goo-kart/ui"
SIZE = 640


def gradient(top, bottom):
    image = Image.new("RGB", (SIZE, SIZE))
    draw = ImageDraw.Draw(image)
    for y in range(SIZE):
        rgb = tuple(round(a + (b - a) * y / (SIZE - 1)) for a, b in zip(top, bottom))
        draw.line((0, y, SIZE, y), fill=rgb)
    return image


frame = gradient((255, 178, 42), (230, 127, 23))
sky = gradient((121, 211, 196), (197, 232, 189))
draw = ImageDraw.Draw(sky)
draw.ellipse((-170, 440, 530, 840), fill="#97cc69")
draw.ellipse((220, 485, 960, 760), fill="#a2d575")
mask = Image.new("L", frame.size)
ImageDraw.Draw(mask).ellipse((52, 48, 588, 735), fill=255)
ImageDraw.Draw(frame).ellipse((26, 18, 614, 765), fill="#fff0b5")
frame.paste(sky, mask=mask)
pilot = Image.open(CAP / "buste-transparent.png").convert("RGBA")
frame.paste(pilot, mask=pilot.getchannel("A"))
for name, folder, size in [
    ("portrait-vitrine", "vitrine/pilotes", 442),
    ("portrait-hud", "hud", 96),
]:
    path = GAME / folder / "vinaigre.webp"
    frame.resize((size, size), Image.Resampling.LANCZOS).save(
        path, quality=95, method=6
    )
    (CAP / (name + ".webp")).write_bytes(path.read_bytes())

board = Image.new("RGB", (1120, 584), "#172c37")
labels = ImageDraw.Draw(board)
font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", 21)
for x, title, path in [
    (0, "Référence de l’équipe", ROOT / "design/persos/vinaigre/reference.png"),
    (560, "Vinaigre Balzamik dans Godot", CAP / "trois-quarts.png"),
]:
    pic = Image.open(path).convert("RGB")
    pic.thumbnail((548, 528), Image.Resampling.LANCZOS)
    board.paste(pic, (x + (560 - pic.width) // 2, (532 - pic.height) // 2))
    labels.text((x + 18, 545), title, font=font, fill="#fff2cb")
board.save(CAP / "comparaison.webp", quality=94)
