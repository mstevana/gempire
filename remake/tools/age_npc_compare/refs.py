import json,sys,os
from PIL import Image, ImageDraw
base=sys.argv[1]; out=sys.argv[2]
d=json.load(open(base+'/sprites.json'))['sprites']
skip={'GROPOT41','GROPOT4C','GROPOT4D','GROPOT4E','GROPOT4F','GROPOTO','GROPOTO2','GROPOTO4','NBC','NBC2','NBC3','POIREAU','POTO2','POTO3','QUARTZ','ROCHE','CACTUS','CHARDON','CRISTAU','COMREB','DCA1','BALISE'}
names=sorted(k[:-3] for k in d if k[:-3] not in skip)
S=4;W=70*S;H=90*S;cols=8
rows=(len(names)+cols-1)//cols
sheet=Image.new('RGB',(cols*W,rows*H),(60,60,70))
dr=ImageDraw.Draw(sheet)
for i,n in enumerate(names):
    f=d[n+'.3D']['frames'][0]
    im=Image.open(base+'/'+f['png']).convert('RGBA')
    im=im.resize((im.width*S,im.height*S),Image.NEAREST)
    x=(i%cols)*W; y=(i//cols)*H
    sheet.paste(im,(x+(W-im.width)//2,y+H-im.height-14),im)
    dr.text((x+4,y+2),n,fill=(255,255,0))
    im.save(out+'/ref_'+n+'.png')
sheet.save(out+'/refs_sheet.png'); print(names)
