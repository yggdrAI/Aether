import math,re,sys
from shapely.geometry import *
from shapely.ops import unary_union as U
from shapely import affinity
import svgelements as se
def lines(d):
    out=[]
    for sub in se.Path(d).as_subpaths():
        p=[]
        for s in se.Path(sub):
            if isinstance(s,se.Move): p.append((s.end.x,s.end.y)); continue
            n=1 if isinstance(s,(se.Line,se.Close)) else 28
            for i in range(1,n+1): q=s.point(i/n); p.append((q.x,q.y))
        out.append([a for i,a in enumerate(p) if i==0 or a!=p[i-1]])
    return out
def st(d,w): # stroke with round ends
    return U([(LineString(l) if len(l)>1 else Point(l[0])).buffer(w/2,quad_segs=16) for l in lines(d)])
def fl(d,grow=0): return U([Polygon(l).buffer(0).buffer(grow,quad_segs=16) for l in lines(d) if len(l)>3])
def c(x,y,r): return Point(x,y).buffer(r,quad_segs=32)
def cap(x,y,w,h): return LineString([(x+h/2,y+h/2),(x+w-h/2,y+h/2)]).buffer(h/2,quad_segs=24)
def soft(g,r): return g.buffer(-r,quad_segs=8).buffer(r,quad_segs=8)
def band(r0,r1,cx=12,cy=20.2,a=46):
    w=Polygon([(cx,cy),(cx-60*math.sin(math.radians(a)),cy-60*math.cos(math.radians(a))),(cx,cy-90),(cx+60*math.sin(math.radians(a)),cy-60*math.cos(math.radians(a)))])
    g=c(cx,cy,r1); g=g.difference(c(cx,cy,r0)) if r0 else g
    return soft(g.intersection(w),.55)
def slash(g): # cut free, then the bar
    l=LineString([(3.2,2.9),(20.8,21.1)]); return U([g.difference(l.buffer(2.35)),l.buffer(1.05,quad_segs=16)])
b1,b2,b3=band(0,4.7),band(7.4,10.9),band(13.6,17.1)
wifi=U([b1,b2,b3]); bang=U([LineString([(12,9.6),(12,15.6)]).buffer(1.25),c(12,19.4,1.45)])
W=2.35
mic=U([cap(0,0,1,1)]); mic=U([LineString([(12,5),(12,11.6)]).buffer(3.6,quad_segs=24),st("M18.9 10.6v1.2a6.9 6.9 0 0 1-13.8 0v-1.2",2.1),st("M12 18.9v2.6M8.6 21.6h6.8",2.1)])
body=fl("M11 4.702a.705.705 0 0 0-1.203-.498L6.413 7.587A1.4 1.4 0 0 1 5.416 8H3a1 1 0 0 0-1 1v6a1 1 0 0 0 1 1h2.416a1.4 1.4 0 0 1 .997.413l3.383 3.384A.705.705 0 0 0 11 19.298z",.55)
w1,w2=st("M15.4 9a4.6 4.6 0 0 1 0 6",W),st("M18.9 5.9a9 9 0 0 1 0 12.2",W)
bt="m7 7 10 10-5 5V2l5 5L7 17"
bell=U([fl("M3.262 15.326A1 1 0 0 0 4 17h16a1 1 0 0 0 .74-1.673C19.41 13.956 18 12.499 18 8A6 6 0 0 0 6 8c0 4.499-1.411 5.956-2.738 7.326z",.7),c(12,18.6,3.1).intersection(box(0,19.1,24,24))])
bell=affinity.translate(bell,0,.2)
top=cap(1.6,3.2,20.8,8.2).difference(c(18.3,7.3,2.45)); low=cap(1.6,13,20.8,8.2); low=U([low.difference(low.buffer(-1.75)),c(5.7,17.1,2.35)])
tri=lambda x,w,h,d=1: soft(Polygon([(x,12-h/2),(x+w*d,12),(x,12+h/2)]),0).buffer(.9,quad_segs=12)
G={
"wifi":wifi,"wifi-high":U([b1,b2]),"wifi-low":b1,"wifi-zero":U([U([b2,b3]).difference(bang.buffer(1.5)),bang]),"wifi-off":slash(wifi),
"ethernet-port":U([fl("M4 5h16a2 2 0 0 1 2 2v6a2 2 0 0 1-2 2h-1v2a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2v-2H4a2 2 0 0 1-2-2V7a2 2 0 0 1 2-2z",.3).difference(st("M7.5 8.4v2.4M10.5 8.4v2.4M13.5 8.4v2.4M16.5 8.4v2.4",1.5))]),
"mic":mic,"mic-off":slash(mic),"volume":body,"volume-1":U([body,w1]),"volume-2":U([body,w1,w2]),"volume-x":slash(U([body,w1,w2])),
"bluetooth":st(bt,W),"bluetooth-connected":U([st(bt,W),c(3.6,12,1.6),c(20.4,12,1.6)]),"bluetooth-off":slash(st(bt,W)),
"bell":bell,"bell-off":slash(bell),"sliders-horizontal":U([top,low]),
"circle-dot":U([c(12,12,10).difference(c(12,12,7.8)),c(12,12,5)]),
"play":tri(7,12.5,15),"pause":U([box(7,5.2,9,18.8).buffer(1),box(15,5.2,17,18.8).buffer(1)]),
"skip-forward":U([tri(3,8,11),tri(12.2,8,11)]),"skip-back":U([tri(21,8,11,-1),tri(11.8,8,11,-1)]),
"music":U([st("M9 18V5l12-2v13",W),c(6,18,3.7),c(18,16,3.7),fl("M9 5l12-2v4L9 9z",.3)]),
"bolt":fl("M13.6 1.5 5 13.4h5.4L9.2 22.5 19 10.2h-5.8z",.5),
}
def d(g):
    out=[]
    for p in ([g] if g.geom_type=='Polygon' else g.geoms):
        if p.area<.05: continue
        for r in [p.exterior,*p.interiors]:
            q=list(r.simplify(.012).coords)[:-1]; out.append('M'+'L'.join(f"{x:.2f} {y:.2f}" for x,y in q)+'z')
    return ''.join(out)
head=open(sys.argv[1]).read()
open(sys.argv[2],'w').write(head.replace('@PATHS@',',\n'.join(f'        "{k}": "{d(g)}"' for k,g in G.items())))
