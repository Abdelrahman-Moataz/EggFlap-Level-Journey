import numpy as np
from scipy import ndimage as ndi

def marching_squares(f, level=0.5):
    """Subpixel contour loops of a scalar field at `level`. Returns list of (N,2) arrays of (x,y)."""
    H,W = f.shape
    pts = {}
    segs = []
    def key_edge(kind,i,j):
        return (kind,i,j)
    # horizontal edges: between (i,j) and (i,j+1); vertical: (i,j)-(i+1,j)
    def hcross(i,j):
        a,b = f[i,j], f[i,j+1]
        t = (level-a)/(b-a) if b!=a else 0.5
        return (j+t, float(i))
    def vcross(i,j):
        a,b = f[i,j], f[i+1,j]
        t = (level-a)/(b-a) if b!=a else 0.5
        return (float(j), i+t)
    def get(kind,i,j):
        k=(kind,i,j)
        if k not in pts:
            pts[k] = hcross(i,j) if kind=='h' else vcross(i,j)
        return pts[k]
    for i in range(H-1):
        for j in range(W-1):
            tl,tr = f[i,j], f[i,j+1]
            bl,br = f[i+1,j], f[i+1,j+1]
            case = (tl>level)*1 | (tr>level)*2 | (br>level)*4 | (bl>level)*8
            if case in (0,15): continue
            # edges: top h(i,j), right v(i,j+1), bottom h(i+1,j), left v(i,j)
            top = get('h',i,j); right = get('v',i,j+1); bottom = get('h',i+1,j); left = get('v',i,j)
            table = {
                1:[(top,left)], 2:[(top,right)], 3:[(left,right)],
                4:[(right,bottom)], 6:[(top,bottom)], 7:[(left,bottom)],
                8:[(bottom,left)], 9:[(top,bottom)], 11:[(right,bottom)],
                12:[(right,left)], 13:[(top,right)], 14:[(top,left)],
                5:[(top,left),(right,bottom)], 10:[(top,right),(bottom,left)],
            }[case]
            for a,b in table: segs.append((a,b))
    # link segments into loops
    from collections import defaultdict
    adj = defaultdict(list)
    for a,b in segs:
        adj[a].append(b); adj[b].append(a)
    loops=[]
    seen=set()
    for a,b in segs:
        e=(a,b)
        if e in seen: continue
        loop=[a,b]; seen.add(e); seen.add((b,a))
        cur=b; prev=a
        while True:
            nxts=[p for p in adj[cur] if p!=prev]
            if not nxts: break
            nxt=nxts[0]
            if nxt==loop[0]:
                break
            loop.append(nxt)
            if (cur,nxt) in seen: break
            seen.add((cur,nxt)); seen.add((nxt,cur))
            prev,cur=cur,nxt
        if len(loop)>20: loops.append(np.array(loop))
    return loops

def resample_closed(pts, n=2000):
    d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(np.vstack([pts,pts[:1]]),axis=0),axis=1))]
    total = d[-1]
    t = np.linspace(0,total,n,endpoint=False)
    closed = np.vstack([pts,pts[:1]])
    x = np.interp(t, d, closed[:,0]); y = np.interp(t, d, closed[:,1])
    return np.c_[x,y], total

def smooth_closed(pts, sigma_px, total):
    n=len(pts); spacing=total/n
    s=max(0.5, sigma_px/spacing)
    rad=int(3*s)
    k=np.exp(-0.5*(np.arange(-rad,rad+1)/s)**2); k/=k.sum()
    out=np.empty_like(pts)
    for d in range(2):
        v=np.r_[pts[-rad:,d], pts[:,d], pts[:rad,d]]
        out[:,d]=np.convolve(v,k,mode='valid')
    return out

def silhouette(mask, sigma_smooth=2.5, ss=4, base_sigma=0.9):
    f = ndi.gaussian_filter(mask.astype(np.float32), base_sigma)
    loops = marching_squares(f, 0.5)
    if not loops: return None, None
    loop = max(loops, key=len)
    # loop is (x,y) at pixel centres; shift to pixel-corner coords for rasterising
    loop = loop + 0.5
    rs, total = resample_closed(loop, 4000)
    sm = smooth_closed(rs, sigma_smooth, total)
    return sm, total
