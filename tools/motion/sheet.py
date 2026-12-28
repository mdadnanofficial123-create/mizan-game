import sys,glob,os
sys.path.insert(0,"tools/motion")
import bvh,numpy as np
from PIL import Image,ImageDraw
import skeletons
def world(m):
    n=len(m.names); 
    return m
def draw(files,out,cols=int(os.environ.get("COLS",10)),W=150,H=170):  # name@from-to shows a part of it. VIEW: 0 from the side, 1 half from the front
    im=Image.new("RGB",(W*cols,H*len(files)),"white"); d=ImageDraw.Draw(im)
    for r,f in enumerate(files):
        f,_,cut=f.partition("@"); m=bvh.read(f); P=m.at; at=[float(v)*m.fps for v in cut.split("-")] if cut else [0,len(P)-1]; at[1]=min(at[1],len(P)-1); top=np.percentile(P[...,1],99.9); low=P[...,1].min(); s=(H-30)/max(top-low,1e-6)
        s=min(s,(H-30)/170.0 if top>50 else s)
        ix=[i for i,n in enumerate(m.names) if "Finger" not in n]
        parts=skeletons.find(m.names); 
        k=int(at[0]); a=P[k,parts["hip.L"]]-P[k,parts["hip.R"]]; a[1]=0; a/=np.linalg.norm(a); fwd=np.cross(a,[0,1,0])
        view=a*0.94+fwd*0.34 if os.environ.get("VIEW")=="1" else fwd*0.94+a*0.34
        for c in range(cols):
            k=int(at[0]+c*(at[1]-at[0])/(cols-1)); q=P[k]-P[int(at[0]),0]*[1,0,1]
            x=(q@view)*s+W*c+W*0.45; y=r*H+H-8-(q[:,1]-low)*s
            for i in ix:
                p=m.parent[i]
                if p>=0: d.line([x[i],y[i],x[p],y[p]],fill=(200,60,40) if "Right" in m.names[i] else (40,80,200) if "Left" in m.names[i] else (0,0,0),width=2)
        d.text((3,r*H+2),os.path.basename(f)+" %.1f to %.1f s"%(at[0]/m.fps,at[1]/m.fps),fill=(0,0,0))
    im.save(out)
if __name__=="__main__": draw(sys.argv[2:],sys.argv[1])
