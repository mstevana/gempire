import json,sys
from PIL import Image
base=sys.argv[1]
d=json.load(open(base+'/sprites.json'))['sprites']
for n in sys.argv[2].split(','):
    f=d[n+'.3D']['frames'][0]
    im=Image.open(base+'/'+f['png']).convert('RGBA'); a=im.getchannel('A')
    l,t,r,b=a.getbbox(); W,H=im.size; s=0.0262
    # profile: width every 1/8 of height from bottom
    prof=[]
    for i in range(8):
        y=int(H-1-(H-t)*(i+0.5)/8)
        row=[x for x in range(W) if a.getpixel((x,y))>0]
        prof.append('%.2f'%((max(row)-min(row)+1)*s) if row else '0')
    print(n,'w=%.2f h=%.2f xc=%.2f'%((r-l)*s,(H-t)*s,((l+r)/2-W/2)*s),'widths(bottom->top):',' '.join(prof))
