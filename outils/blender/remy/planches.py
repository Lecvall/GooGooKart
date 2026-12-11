"""Compose les portraits et la comparaison à partir des quatre rendus de capturer.gd."""
from pathlib import Path
import sys
from PIL import Image, ImageDraw, ImageFont

root=Path(__file__).resolve().parents[3]
source=Path(sys.argv[1])
preuves=root/"captures/persos/remy"
jeu=root/"goo-goo-kart/ui"
font="/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
bold=font.replace(".ttf","-Bold.ttf")


def portrait():
    n=700
    scene=Image.new("RGBA",(n,n))
    draw=ImageDraw.Draw(scene)
    for y in range(n):
        k=y/n
        draw.line((0,y,n,y),fill=(int(21-12*k),int(142-46*k),int(144-43*k)))
    draw.ellipse((30,18,670,825),fill="#f7e3a1")
    inner=Image.new("RGBA",(n,n))
    sky=ImageDraw.Draw(inner)
    for y in range(n):
        k=y/n
        sky.line((0,y,n,y),fill=(int(91+89*k),int(177+49*k),int(226+13*k)))
    sky.ellipse((-211,469,385,841), fill="#96cd63")
    sky.ellipse((246,502,895,830), fill="#80b94b")
    mask=Image.new("L",(n,n))
    ImageDraw.Draw(mask).ellipse((72,61,628,808),fill=255)
    scene.paste(inner,(0,0),mask)
    scene.alpha_composite(Image.open(source/"buste.png").convert("RGBA"))
    for d,px in [("hud",96),("vitrine/pilotes",442)]:
        target=scene.convert("RGB").resize((px,px),Image.Resampling.LANCZOS)
        target.save(jeu/d/"remy.webp",quality=92,method=6)
        target.save(preuves/("portrait-"+d.split("/")[0]+".png"))


def planche():
    sheet=Image.open(root/"design/persos/remy/fiche.webp").convert("RGB")
    board=Image.new("RGB",(1140,1476),"#f6efe0")
    draw=ImageDraw.Draw(board)
    draw.text((30,20),"Rémy Gerbe-bille",font=ImageFont.truetype(bold,38),fill="#382e2a")
    draw.text((32,74),"Dessin de l’équipe et vues du modèle intégré",font=ImageFont.truetype(font,21),fill="#615348")
    for i,(label,nom,box) in enumerate([("Au volant","kart",(136,0,466,378)),
            ("De face","face",(470,18,744,461)),("De trois quarts","profil",(23,371,504,993))]):
        x=24+i*374
        draw.text((x,119),label,font=ImageFont.truetype(bold,23),fill="#47352c")
        crop=sheet.crop(box)
        crop.thumbnail((354,363),Image.Resampling.LANCZOS)
        board.paste(crop,(x+(354-crop.width)//2,158+(363-crop.height)//2))
        draw.rounded_rectangle((x,541,x+354,900),radius=18,fill="#dce8df")
        render=Image.open(source/(nom+".png")).convert("RGBA").resize((354,354),Image.Resampling.LANCZOS)
        board.paste(render,(x,543),render)
    draw.text((32,934),"Depuis la caméra de poursuite",font=ImageFont.truetype(bold,28),fill="#382e2a")
    if (preuves/"poursuite.png").is_file():
        course=Image.open(preuves/"poursuite.png").convert("RGB")
        course.thumbnail((1080,472),Image.Resampling.LANCZOS)
        board.paste(course,((1140-course.width)//2,984))
    board.save(preuves/"comparaison.webp",quality=92)

portrait()
planche()
