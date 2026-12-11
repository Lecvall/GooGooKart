"""Compose les portraits et la comparaison à partir des vues transparentes de Godot."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont, ImageFilter

root = Path(__file__).resolve().parents[3]
proof = root/'captures/persos/dj_alpinus'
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
    out=ui/folder/'dj_alpinus.webp'
    portrait(source,size).save(out,quality=94,method=6)
    (proof/('portrait-'+folder.split('/')[0]+'.webp')).write_bytes(out.read_bytes())


paper=Image.new('RGB',(1120,585),'#163742')
draw=ImageDraw.Draw(paper)
for x,name,path in [(0,'Référence de l’équipe',root/'design/persos/dj_alpinus/reference.webp'),
                    (560,'DJ Alpinus au volant · Godot',proof/'face.png')]:
    actor=Image.open(path).convert('RGBA')
    actor=actor.crop(actor.getbbox() if x else (24,69,758,679))
    actor.thumbnail((530,502),Image.Resampling.LANCZOS)
    draw.rectangle((x,0,x+559,531),fill='#72bff0')
    paper.paste(actor,(x+(560-actor.width)//2,(532-actor.height)//2),actor)
    draw.text((x+18,546),name,font=ImageFont.truetype(font,21),fill='#fff5de')
paper.save(proof/'comparaison.webp',quality=94)
