"""Compose les portraits et la comparaison à partir des vues transparentes de Godot."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont, ImageFilter

root = Path(__file__).resolve().parents[3]
proof = root/'captures/persos/margeniol'
ui = root/'goo-goo-kart/ui'
font = '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'

def portrait(source, size):
    side=640
    bg=Image.new('RGBA',(side,side),'#537143')
    draw=ImageDraw.Draw(bg)
    draw.ellipse((25,16,615,690),fill='#f3df94')
    draw.ellipse((50,39,590,662),fill='#8fc6d7')
    hill=Image.new('RGBA',bg.size)
    hd=ImageDraw.Draw(hill)
    hd.ellipse((-380,421,510,800),fill='#96be73')
    hd.ellipse((189,459,880,820),fill='#7da657')
    clip=Image.new('L',bg.size)
    ImageDraw.Draw(clip).ellipse((50,39,590,662),fill=255)
    bg.alpha_composite(Image.composite(hill,Image.new('RGBA',bg.size),clip))
    actor=Image.open(proof/source).convert('RGBA')
    shadow=Image.new('RGBA',actor.size,'#394739')
    shadow.putalpha(actor.getchannel('A').filter(ImageFilter.GaussianBlur(6)).point(lambda v:v//3))
    bg.alpha_composite(shadow,(6,6))
    bg.alpha_composite(actor)
    return bg.convert('RGB').resize((size,size),Image.Resampling.LANCZOS)

for source,size,folder in [('visage.png',96,'hud'),('buste.png',442,'vitrine/pilotes')]:
    out=ui/folder/'margeniol.webp'
    portrait(source,size).save(out,quality=94,method=6)
    (proof/('portrait-'+folder.split('/')[0]+'.webp')).write_bytes(out.read_bytes())

paper=Image.new('RGB',(1400,850),'#e9e5d7')
draw=ImageDraw.Draw(paper)
def label(x,y,text,size):
    draw.text((x,y),text,font=ImageFont.truetype(font,size),fill='#253c32')

label(30,18,'Margeniol-Gardenwarfer II',38)
label(34,84,'Fiche de l’équipe',20)
label(626,84,'Silhouette en pied',20)
label(1022,84,'Détails du képi',20)
sheet=Image.open(root/'design/persos/margeniol/fiche.png')
sheet.thumbnail((539,700))
paper.paste(sheet,(30,121))
def panel(source,box,xy):
    im=Image.open(proof/source).convert('RGBA')
    im=im.crop(im.getbbox())
    im.thumbnail(box,Image.Resampling.LANCZOS)
    paper.paste(im,xy,im)
panel('debout.png',(435,657),(559,140))
panel('visage.png',(348,348),(1015,133))
label(1015,515,'Pose au volant',20)
panel('trois-quarts.png',(316,272),(1052,553))
paper.save(proof/'fiche-modele.webp',quality=92)
