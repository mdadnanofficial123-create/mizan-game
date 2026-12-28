import sys,glob,os
sys.path.insert(0,"tools/motion")
import bvh,numpy as np
from PIL import Image,ImageDraw
import skeletons
def world(m):
    n=len(m.names); 
    return m
def draw(files,out,cols=10,W=150,H=170):
    im=Image.new("RGB",(W*cols,H*len(files)),"white"); d=ImageDraw.Draw(im)
    for r,f in enumerate(files):
        m=bvh.read(f); P=m.at; top=np.percentile(P[...,1],99.9); low=P[...,1].min(); s=(H-30)/max(top-low,1e-6)
        s=min(s,(H-30)/170.0 if top>50 else s)
        ix=[i for i,n in enumerate(m.names) if "Finger" not in n]
        parts=skeletons.find(m.names); 
        a=P[0,parts["hip.L"]]-P[0,parts["hip.R"]]; a[1]=0; a/=np.linalg.norm(a); fwd=np.cross(a,[0,1,0])
        view=fwd*0.94+a*0.34   # from the side
        for c in range(cols):
            k=int(c*(len(P)-1)/(cols-1)); q=P[k]-P[0,0]*[1,0,1]
            x=(q@view)*s+W*c+W*0.45; y=r*H+H-8-(q[:,1]-low)*s
            for i in ix:
                p=m.parent[i]
                if p>=0: d.line([x[i],y[i],x[p],y[p]],fill=(200,60,40) if "Right" in m.names[i] else (40,80,200) if "Left" in m.names[i] else (0,0,0),width=2)
        d.text((3,r*H+2),os.path.basename(f)+" %.1fs"%(len(P)/m.fps),fill=(0,0,0))
    im.save(out)
if __name__=="__main__": draw(sys.argv[2:],sys.argv[1])
