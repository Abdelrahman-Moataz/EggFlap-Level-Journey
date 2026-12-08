import numpy as np, math, json, os
from PIL import Image
from scipy import ndimage as ndi
src=open('/tmp/rig/build3.py').read().split("for B in (26,40,55):")[0]
g={}; exec(src,g)
build=g['build']; load=g['load']; comp=g['comp']; check=g['check']; pL=g['pL']; pR=g['pR']
W,H=441,288
build(26); S=load()
print('sweep:')
bad=[]
for ang in range(-35,36,5):
    C,A=comp(S,ang); f,h=check(A)
    print(f'  {ang:+4d} frags {f} holes {h}')
    if f or h: bad.append(ang)
print('BAD',bad)
BRIGHT=(0x9f,0xd7,0xff); DARK=(0x14,0x12,0x2f)
def shot(ang,bg,name,scale=3):
    C,A=comp(S,ang)
    out=(C*A[...,None]+np.array(bg,np.float32)*(1-A[...,None]))
    img=Image.fromarray(np.clip(out,0,255).astype(np.uint8)).transpose(Image.FLIP_LEFT_RIGHT)
    img=img.resize((W*scale,H*scale),Image.LANCZOS)
    img.save(f'/tmp/rig/{name}.png'); return img
for bg,tag in ((BRIGHT,'bright'),(DARK,'dark')):
    shot(-30,bg,f'x-up-{tag}'); shot(30,bg,f'x-down-{tag}')
os.makedirs('/tmp/rig/frames',exist_ok=True)
for f in os.listdir('/tmp/rig/frames'): os.remove('/tmp/rig/frames/'+f)
def ang_for(t,time):
    idle=0.10*math.sin(6*time); cycle=-0.52*math.cos(2*math.pi*t)
    ease=min(max((t-0.70)/0.30,0.0),1.0)
    return cycle*(1-ease)+idle*ease
N=66
for i in range(N):
    t=i/(N-1); C,A=comp(S,ang_for(t,i/30.0))
    out=(C*A[...,None]+np.array(DARK,np.float32)*(1-A[...,None]))
    img=Image.fromarray(np.clip(out,0,255).astype(np.uint8)).transpose(Image.FLIP_LEFT_RIGHT)
    img.resize((W*3,H*3),Image.LANCZOS).save(f'/tmp/rig/frames/f{i:03d}.png')
print('frames done')
