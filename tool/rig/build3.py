import numpy as np, math, json, sys
from collections import deque
from PIL import Image, ImageDraw
from scipy import ndimage as ndi
sys.path.insert(0,'/tmp/rig')
from march import marching_squares, resample_closed, smooth_closed
W,H=441,288; SS=4
SRC='/downloads/birds/t8_dragon.png'
a=np.asarray(Image.open(SRC).convert('RGBA')).astype(np.float32)
al=a[...,3]/255.0; rgb=a[...,:3]
R,G,B=rgb[...,0],rgb[...,1],rgb[...,2]
mx=rgb.max(2); mn=rgb.min(2); sat=mx-mn
halo=(mx>135)&(sat<95)
navy=(B>R+6)&(mx<95)
bad=ndi.binary_dilation(halo|navy,iterations=1)

base=ndi.binary_fill_holes(al>0.45)
lab,n=ndi.label(base,np.ones((3,3)))
base=lab==(np.argmax(ndi.sum(base,lab,range(1,n+1)))+1)
interior=base&~bad
lab,n=ndi.label(interior,np.ones((3,3)))
interior=ndi.binary_fill_holes(lab==(np.argmax(ndi.sum(interior,lab,range(1,n+1)))+1))
rs,tot=resample_closed(marching_squares(ndi.gaussian_filter(interior.astype(np.float32),0.8),0.5)[0]+0.5,4000)
poly=smooth_closed(rs,2.0,tot)
big=Image.new('L',(W*SS,H*SS),0)
ImageDraw.Draw(big).polygon([(x*SS,y*SS) for x,y in poly],fill=255)
alpha=np.asarray(big.resize((W,H),Image.BOX)).astype(np.float32)/255.0
alpha[alpha<0.02]=0
solid=alpha>0.5
print('alpha levels',len(np.unique((alpha*255).astype(np.uint8))),'solid px',int(solid.sum()))

src_col=(~bad)&(al>0.6)
lab,n=ndi.label(src_col,np.ones((3,3)))
src_col=lab==(np.argmax(ndi.sum(src_col,lab,range(1,n+1)))+1)
idx=ndi.distance_transform_edt(~src_col,return_distances=False,return_indices=True)
clean_rgb=rgb[idx[0],idx[1]]
NAVY=np.array([0x18,0x20,0x30],np.float32)
def band_of(al_,px):
    m4=np.asarray(Image.fromarray((al_*255).astype(np.uint8)).resize((W*SS,H*SS),Image.BILINEAR))>127
    inner=ndi.binary_erosion(m4,iterations=int(round(px*SS)))
    b=(m4&~inner).astype(np.float32)
    b=np.asarray(Image.fromarray((b*255).astype(np.uint8)).resize((W,H),Image.BOX)).astype(np.float32)/255.0
    return b*(al_>0.02)
band=band_of(alpha,1.5)
art=clean_rgb*(1-band[...,None])+NAVY*band[...,None]

seeds={'body':(215,190),'far':(45,105),'near':(395,95)}
walls=ndi.binary_dilation(navy,iterations=1)&solid
free=solid&~walls
region=np.full((H,W),-1,np.int8); dq=deque()
for i,(sx,sy) in enumerate(seeds.values()):
    if free[sy,sx]: region[sy,sx]=i; dq.append((sy,sx))
    else:
        ys,xs=np.nonzero(free); d=(xs-sx)**2+(ys-sy)**2; k=d.argmin()
        region[ys[k],xs[k]]=i; dq.append((ys[k],xs[k]))
while dq:
    y,x=dq.popleft(); r=region[y,x]
    for dy in (-1,0,1):
        for dx in (-1,0,1):
            ny,nx=y+dy,x+dx
            if 0<=ny<H and 0<=nx<W and free[ny,nx] and region[ny,nx]==-1:
                region[ny,nx]=r; dq.append((ny,nx))
unass=region<0
if unass.any():
    idxr=ndi.distance_transform_edt(unass,return_distances=False,return_indices=True)
    region=np.where(unass, region[idxr[0],idxr[1]], region)
# soft ownership over the whole frame so the anti-aliased rim keeps its region
idxr=ndi.distance_transform_edt(region<0,return_distances=False,return_indices=True)
own=region[idxr[0],idxr[1]]
wf=solid&(region==1); wn=solid&(region==2); bm=solid&(region==0)
def seam_pivot(wm,bmm):
    seam=wm&ndi.binary_dilation(bmm,iterations=1)
    ys,xs=np.nonzero(seam); top=ys.min(); sel=ys<=top+3
    return (float(xs[sel].mean()),float(top+1))
pL=seam_pivot(wf,bm); pR=seam_pivot(wn,bm)
print('pivots',[round(v,1) for v in pL],[round(v,1) for v in pR])
dbody=ndi.distance_transform_edt(~bm)
idxb=ndi.distance_transform_edt(~bm,return_distances=False,return_indices=True)
body_col=art[idxb[0],idxb[1]]
# a smooth body-only colour field, so the shoulder fill reads as body rather
# than picking up whatever dark outline pixel happens to be nearest
wm=bm.astype(np.float32)
num=np.stack([ndi.gaussian_filter(art[...,k]*wm,9.0) for k in range(3)],-1)
den=ndi.gaussian_filter(wm,9.0)[...,None]+1e-6
body_fill=num/den

def build(B):
    sock=ndi.binary_dilation(((wf|wn)&(dbody<=B)),iterations=2)&solid
    body_a=np.where((own==0)|sock, alpha, 0.0)
    body_rgb=art.copy()
    m=sock&(own!=0)
    body_rgb=art.copy()   # the socket keeps the wing-root art: exposed, it reads as a joint
    far_a=np.where(own==1,alpha,0.0); near_a=np.where(own==2,alpha,0.0)
    for nm,aa,rr in (('spr_body',body_a,body_rgb),('spr_far',far_a,art),('spr_near',near_a,art)):
        Image.fromarray(np.dstack([np.clip(rr,0,255),aa*255]).astype(np.uint8),'RGBA').save(f'/tmp/rig/{nm}.png')
    return sock

def load():
    return {k:np.asarray(Image.open(f'/tmp/rig/{k}.png')).astype(np.float32) for k in ('spr_far','spr_body','spr_near')}
def comp(S,ang):
    A=np.zeros((H,W),np.float32); C=np.zeros((H,W,3),np.float32)
    for k,a_,piv in (('spr_far',-ang,pL),('spr_body',0.0,None),('spr_near',ang,pR)):
        im=S[k]; al_=im[...,3]/255.0; rg=im[...,:3]
        if a_!=0.0:
            px,py=piv; th=math.radians(a_); c,s=math.cos(th),math.sin(th)
            M=np.array([[c,s],[-s,c]]); off=np.array([px,py])-M@np.array([px,py])
            al_=ndi.affine_transform(al_,M,offset=off,order=1)
            rg=np.stack([ndi.affine_transform(rg[...,k2],M,offset=off,order=1) for k2 in range(3)],-1)
        al_=np.clip(al_,0,1)
        C=C*(1-al_[...,None])+rg*al_[...,None]; A=A+al_*(1-A)
    return C,A
def check(A):
    m=A>0.5; lab,n=ndi.label(m,np.ones((3,3)))
    if n<=1: return 0,0
    return int(n-1), int((ndi.binary_fill_holes(m)&~m).sum())

for B in (26,40,55):
    build(B); S=load()
    res=[]
    for ang in range(-35,36,5):
        C,A=comp(S,ang); f,h=check(A); res.append((ang,f,h))
    print('B',B,'frags',max(r[1] for r in res),'holes',max(r[2] for r in res),
          'bad angles',[r[0] for r in res if r[1] or r[2]])
json.dump({'pivotLX':pL[0],'pivotLY':pL[1],'pivotRX':pR[0],'pivotRY':pR[1]},open('/tmp/rig/pivots3.json','w'),indent=1)
