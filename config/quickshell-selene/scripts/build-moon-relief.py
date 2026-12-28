#!/usr/bin/env python3
"""build-moon-relief.py [folder] - the ground of the lake moon (assets/painted/moon-relief.png), made from the painted moon over the lake
(assets/painted/lake-moon.png): r,g slope of the ground (0.5 = level), b its tone (painted seas, craters, rays).
shaders/lake-moon.frag lights it."""
import os, sys
import numpy as np
from PIL import Image, ImageFilter
P=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','assets','painted',''); OUT=sys.argv[1] if len(sys.argv)>1 else P
N=640; H=P+'lake-moon.png'
rng=np.random.default_rng(11); Y,X=np.mgrid[0:N,0:N]; x=(X+.5)/N*2-1; y=(Y+.5)/N*2-1; k=1/0.985; x*=k; y*=k; r2=x*x+y*y; z=np.sqrt(np.clip(1-r2,0,1)); on=r2<1.0
tone=np.asarray(Image.open(H).convert('L').resize((N,N),Image.LANCZOS)).astype(float)/255
def bl(a,s): return np.asarray(Image.fromarray((np.clip(a,0,1)*255).astype('uint8')).filter(ImageFilter.GaussianBlur(s))).astype(float)/255
sea=np.clip((0.80-bl(tone,5))/0.35,0,1)*on
h=np.zeros((N,N)); mark=np.zeros((N,N))
def crater(cx,cy,R,deep,peak=False,ray=0.0):
    cz=np.sqrt(max(0,1-cx*cx-cy*cy)); b=R*(3.4 if not ray else 14)/2*N/k*1.05+4; i0,i1=int(max(0,(cy/k+1)/2*N-b)),int(min(N,(cy/k+1)/2*N+b)); j0,j1=int(max(0,(cx/k+1)/2*N-b)),int(min(N,(cx/k+1)/2*N+b))
    if i1<=i0 or j1<=j0: return
    s=np.s_[i0:i1,j0:j1]; d=np.sqrt(np.maximum(0,2-2*(x[s]*cx+y[s]*cy+z[s]*cz)))/R; soft=np.clip(d,0,3)
    a=np.arctan2(y[s]-cy,x[s]-cx); wob=1+0.05*np.sin(a*5+cx*40)+0.035*np.sin(a*9+cy*50); q=soft/wob
    prof=np.where(q<1,(q**2.6-1)*1.0,0)+0.62*np.exp(-((q-1.02)/0.17)**2)+0.16*np.exp(-np.clip(q-1,0,None)/0.45)*(q>1)
    if peak: prof+=0.45*np.exp(-(q/0.20)**2)
    h[s]=h[s]*(1-0.55*np.clip(1.15-q,0,1))+prof*deep*R; mark[s]+=0.10*np.exp(-((q-1.0)/0.22)**2)-0.10*(q<0.86)*(1-q*0.6)
    if ray:
        far=np.sqrt(np.maximum(0,2-2*(x[s]*cx+y[s]*cy+z[s]*cz)))/R; st=np.clip(0.5+0.5*np.sin(a*7+1.3*np.sin(a*3+cx*9)),0,1)**5*np.exp(-far/4.2)*(far>1); mark[s]+=ray*st
pts=[]
for i in range(420):
    a=rng.uniform(0,2*np.pi); rr=np.sqrt(rng.uniform(0,0.985)); cx,cy=rr*np.cos(a),rr*np.sin(a); R=0.020*(1-rng.uniform())**-0.60; R=min(R,0.125); m=sea[int(np.clip((cy/k+1)/2*N,0,N-1)),int(np.clip((cx/k+1)/2*N,0,N-1))]
    if m>0.4 and (R>0.03 or rng.uniform()<0.75): continue
    pts.append((R,cx,cy))
pts.sort(reverse=True)
for R,cx,cy in pts: crater(cx,cy,R,0.30 if R<0.05 else 0.20,peak=R>0.055)
for cx,cy,R in ((0.40,0.66,0.060),(-0.36,0.16,0.040),(0.08,-0.09,0.036)): crater(cx,cy,R,0.32,True,0.30)          # three young ones with bright rays
rough=np.zeros((N,N))
for s,a in ((9,.010),(4,.006),(2,.003)): rough+=a*(lambda q:(q-q.mean())/q.std())(np.asarray(Image.fromarray((rng.uniform(0,1,(N,N))*255).astype('uint8')).filter(ImageFilter.GaussianBlur(s))).astype(float))
h=h+rough*(1-0.65*sea)*0.6-0.030*bl(sea,4)
gx=np.gradient(h,axis=1)*N/2; gy=np.gradient(h,axis=0)*N/2; f=np.clip(z*1.6,0,1); gx*=f; gy*=f
t=np.clip(tone*0.86+0.10+mark*(1-.4*sea),0,1); t=np.where(on,t,t*0+np.median(t[on]))
out=np.dstack([np.clip(.5+gx*.22,0,1),np.clip(.5+gy*.22,0,1),t])
Image.fromarray((out*255).round().astype('uint8'),'RGB').resize((512,512),Image.LANCZOS).save(os.path.join(OUT,'moon-relief.png'),optimize=True)
