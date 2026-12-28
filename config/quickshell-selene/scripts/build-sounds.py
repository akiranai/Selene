#!/usr/bin/env python3
"""build-sounds.py - Selene's sounds (assets/sounds/): a vibraphone, all in one scale (D major
pentatonic). Real recordings (scripts/sounds-src/, CC0), played by the score at the end, in a small room, each sound
at its own loudness. Only needed to change them: python3 scripts/build-sounds.py (NumPy and ffmpeg).

  open, change, close   a menu opens, turns into another one, closes       lock, unlock, wrong
  message, urgent       a notification                                     saved        a picture, a replay, a palette
  reminder              a timer, the calendar                              tick-0 … 10  the volume, higher with the level

A score: "instrument note start level side length", start and length in seconds, level in dB, side from -1 (left) to 1;
a, z = seconds to come and to go, h, l = low-pass and high-pass in Hz. Instruments: B vibraphone-bowed, V vibraphone.

Your own: same-named WAVs in ~/.config/selene/sounds/ win over these (Sounds.qml).
"""
import json, math, subprocess, sys, wave
from pathlib import Path
import numpy as np
HERE = Path(__file__).resolve().parent
SRC, OUT = HERE / "sounds-src", Path(sys.argv[1]) if len(sys.argv) > 1 else HERE.parent / "assets" / "sounds"
SR=48000; NOTES=json.load(open(SRC/'notes.json')); SEMI=dict(C=0,Cs=1,D=2,Ds=3,E=4,F=5,Fs=6,G=7,Gs=8,A=9,As=10,B=11)
hz=lambda n:440*2**((SEMI[n[:-1]]-9)/12+int(n[-1])-4)
SCALE=['D5','E5','Fs5','A5','B5','D6','E6','Fs6','A6','B6','D7']
def ramp(n): return .5-.5*np.cos(np.linspace(0,np.pi,max(2,int(n))))
def filt(x,lo=None,hi=None,o=3):
    n=len(x); N=1<<int(np.ceil(np.log2(2*n))); F=np.fft.rfft(x,N,axis=0); f=np.maximum(np.fft.rfftfreq(N,1/SR),1); g=np.ones(len(f))
    if lo: g/=np.sqrt(1+(lo/f)**(2*o))
    if hi: g/=np.sqrt(1+(f/hi)**(2*o))
    return np.fft.irfft(F*g[:,None],N,axis=0)[:n]
def loud(x):
    y=filt(x,300,9000,2); q=np.concatenate([np.zeros(2401),np.cumsum((y**2).mean(1))]); q=np.concatenate([q,np.full(2400,q[-1])]); return 10*np.log10((q[4800:]-q[:-4800]).max()/4800+1e-12)
CACHE={}
def rec(p):
    if p not in CACHE:
        r=subprocess.run(['ffmpeg','-v','error','-i',str(SRC/p),'-ac','2','-ar',str(SR),'-f','f32le','-'],capture_output=True,check=True).stdout; CACHE[p]=np.frombuffer(r,np.float32).reshape(-1,2).astype(float)
    return CACHE[p]
def pitch(x,r,n):                                     # play faster or slower by r with a windowed sinc (16 points each side), n samples long
    pos=np.arange(n)*r; pos=pos[pos<len(x)-20]; i=np.floor(pos).astype(int); fr=pos-i; X=np.vstack([np.zeros((16,2)),x,np.zeros((20,2))]); o=np.zeros((len(pos),2)); c=min(1,1/r)
    for k in range(-15,17): d=fr-k; w=np.sinc(d*c)*c*(.5+.5*np.cos(np.pi*np.clip(d/16.5,-1,1))); o+=X[i+16+k]*w[:,None]
    return o
# soft top for hard instruments: low-pass as a multiple of the note, never below …; the stroke itself a little quieter (how much, how long); how fast a note comes
HI=dict(B=5.0)
LOWEST=dict(B=3000)
SOFT=dict(V=(.25,.012))
ATT=dict(V=.003)
FIX={}
def near(y,f):                                        # what a finished note really sounds like in its first third of a second, in cents beside f
    s=y.mean(1)[int(.012*SR):int(.36*SR)]; s=s*np.hanning(len(s)); n=1<<18; Q=np.abs(np.fft.rfft(s,n)); fr=SR/n; top=Q.max(); best=None
    for h in (1,2,3,4):
        a,b=int(f*h*2**(-90/1200)/fr),int(f*h*2**(90/1200)/fr)+2; i=a+int(Q[a:b].argmax()); l=20*np.log10(Q[i]/top+1e-9)
        if l>-14 and a<i<b-1:
            u,v,w=Q[i-1],Q[i],Q[i+1]; d=(u-w)/(2*(u-2*v+w)) if u-2*v+w else 0; return 1200*math.log2((i+d)*fr/(f*h))
    return 0
def raw(k,f,p,first,r,sec):
    x=rec(p); N=int(sec*SR)
    if k in 'GB': L=int(N*r)+64; i=min(max(0,first-L//2),max(0,len(x)-L)); return pitch(x[i:i+L],r,N)
    return pitch(x[first:first+int(N*r)+80],r,N)
def note(k,n,sec,a=None,z=None,hi=None,lo=None):
    f=hz(n); p,f0,first=min(NOTES[k],key=lambda q:abs(math.log2(f/q[1])))
    if (k,n) not in FIX:                              # tune by what is heard, not by the label
        y=raw(k,f,p,first,f/f0,.5); c=near(y,f); FIX[k,n]=2**(-c/1200) if abs(c)<75 else 1
    y=raw(k,f,p,first,f/f0*FIX[k,n],sec); a=(.35 if k in 'GB' else ATT.get(k,.0014)) if a is None else a
    if k in 'GB': z=sec*.55 if z is None else z; y=filt(y,f*.72,max(LOWEST[k],min(8000,f*HI[k])),3)
    else: z=(min(.6,sec*.45) if sec<1.5 else min(1.9,sec*.62)) if z is None else z; y=filt(y,(lo or f*.62) if k!='M' else max(90,f*.45),hi or (max(LOWEST[k],min(9000,f*HI[k])) if k in HI else 8500),5 if k in 'KT' else 3)
    if k in SOFT: h,u=SOFT[k]; y=y*(1-h*np.exp(-np.arange(len(y))/SR/u))[:,None]
    q=np.sqrt((y**2).mean(0))+1e-9; g=np.clip(np.sqrt(q[::-1]/q),.35,2.8); y=y*g            # both sides equally strong; where a note sits is decided in the score
    y=y.copy(); A=int(a*SR); Z=min(len(y)//2 if k not in 'GB' else len(y)-A,int(z*SR)); y[:max(2,A)]*=ramp(A)[:,None]; y[-max(2,Z):]*=ramp(Z)[::-1][:,None]
    return y*10**((-20-loud(y))/20)
class Mix:
    def __init__(s,sec): s.x=np.zeros((int(sec*SR),2))
    def put(s,x,at=0,db=0,pan=0):
        i=int(at*SR); x=x[:max(0,len(s.x)-i)]; mid=x.mean(1,keepdims=True); x=mid+(x-mid)*.8; s.x[i:i+len(x)]+=x*10**(db/20)*np.array([np.cos((pan+1)*np.pi/4),np.sin((pan+1)*np.pi/4)])*1.414; return s
    def play(s,t):                                    # "H D4 0 -3 .2 1.6 a.3 z.8 h2000 ; …" instrument, note, start, level, side, length
        for q in t.split(';'):
            w=q.split()
            if not w: continue
            k,n,at,db=w[0],w[1],float(w[2]),float(w[3]); pan=float(w[4]) if len(w)>4 else 0; sec=float(w[5]) if len(w)>5 else 1.4; o={dict(a='a',z='z',h='hi',l='lo')[u[0]]:float(u[1:]) for u in w[6:]}; s.put(note(k,n,sec,**o),at,db,pan)
        return s
    def room(s,decay=1.2,wet=.16,pre=.018,dark=1.0):
        g=np.random.default_rng(3); n=int(decay*1.3*SR); t=np.arange(n)/SR; ir=np.zeros((n,2))
        for lo,hi,k,a in ((160,400,1.0,.7),(400,1000,1.0,1),(1000,2400,.86,.85),(2400,5000,.62,.5*dark),(5000,9500,.36,.18*dark)): ir+=a*filt(g.standard_normal((n,2)),lo,hi,2)*(np.exp(-6.9*t/(decay*k))*(1-np.exp(-t/.012)))[:,None]
        for d,a,p in ((.0091,.8,-.6),(.0143,.7,.6),(.0211,.55,-.3),(.0293,.45,.4),(.0397,.35,-.7),(.0467,.28,.7)): i=int(d*SR); ir[i]+=a*14*np.array([1-p,1+p])/2
        ir/=np.sqrt((ir**2).sum(0)); m=1<<int(np.ceil(np.log2(len(s.x)+n))); v=np.fft.irfft(np.fft.rfft(s.x,m,axis=0)*np.fft.rfft(ir,m,axis=0),m,axis=0)[:len(s.x)]; p=int(pre*SR); v=np.vstack([np.zeros((p,2)),v])[:len(s.x)]; s.x=s.x+wet*2.2*v; return s
# how loud each one is, in dB
LEVEL=dict(open=-28,change=-31,close=-30,message=-28,urgent=-25,reminder=-26,saved=-30,lock=-28,unlock=-26,wrong=-29,tick=-36)
def save(name,m,level=None):
    x=filt(m.x,55,None,2); q=np.sqrt((x**2).mean(0))+1e-9; x=x*np.clip(np.sqrt(q[::-1]/q),.5,2)**.85; x*=10**(((level if level is not None else LEVEL[name.split('-')[0]])-loud(x))/20); pk=np.abs(x).max(); x*=min(1,.5/pk); n=int((.35 if len(x)>SR else .1 if len(x)>SR//3 else .03)*SR); x[-n:]*=ramp(n)[::-1][:,None]; 
    with wave.open(str(OUT/f'{name}.wav'),'wb') as w: w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR); w.writeframes((np.clip(x,-1,1)*32767+np.random.default_rng(1).uniform(-.5,.5,x.shape)).astype('<i2').tobytes())
def fam(room,moments,tick,extra={}):
    for k,(sec,t) in moments.items():
        m=Mix(sec).play(t)
        for x,at,db,pan in (extra[k]() if k in extra else []): m.put(x,at,db,pan)
        d,wet=room; q=dict(close=(.7,.8),change=(.7,.9),wrong=(.5,.6),lock=(1.35,1.2),unlock=(1.35,1.2)).get(k,(1,1)); save(k,m.room(d*q[0],wet*q[1]))
    for i,n in enumerate(SCALE): save(f'tick-{i}',tick(n),-36-i*.3)

# ── the score ──
def trem(m,hz_=4.6,d=.16): t=np.arange(len(m.x))/SR; m.x=m.x*(1-d*np.clip(t/.35,0,1)*(.5+.5*np.sin(2*np.pi*hz_*t-1.2)))[:,None]; return m
O=Mix.room; Mix.room=lambda s,*a,**q:O(trem(s),*a,**q)
try: fam((1.6,.14),dict(
 open=(2.6,'V D5 0 -4 -.2 2.4; V A5 .006 -7 .2 2.3; V E6 .17 -8 .1 2.0; V Fs5 .176 -9 -.1 2.2'),
 close=(1.5,'V A5 0 -6 .15 .9 z.6; V E5 .004 -9 -.1 .9 z.6; V D5 .13 -4 0 1.2 z.8'),
 change=(1.5,'V Fs5 0 -6 -.3 1.0; V E5 .13 -5 .1 1.2; V B5 .134 -10 .3 1.1'),
 message=(2.0,'V B5 0 -4 -.15 1.6; V Fs5 .004 -9 .1 1.6; V D6 .145 -6 .15 1.6'),
 urgent=(2.3,'V A5 0 -3 -.1 .7 z.4; V D5 .003 -7 0 .7 z.4; V A5 .18 -3 .1 .7 z.4; V D5 .183 -7 0 .7 z.4; V D6 .37 -2 0 1.5; V Fs5 .373 -6 0 1.5; V A5 .85 -8 -.1 1.1; V D6 1.02 -7 .1 1.2'),
 reminder=(4.4,'V A5 0 -4 -.1 1.3; V D4 .005 -8 0 1.9; V B5 .32 -4 .1 1.3; V Fs5 .64 -4 -.1 1.5; V E5 1.02 -5 .1 1.4; V B4 1.025 -9 0 1.8; V D5 1.36 -4 0 1.6; V A5 1.90 -8 .2 1.6; V Fs5 1.905 -10 -.2 1.6; V D4 1.91 -8 0 2.4; V E6 2.25 -13 .1 1.8'),
 saved=(1.8,'V A5 0 -7 -.3 1.2; V D6 .062 -6 .25 1.2; V Fs6 .128 -7 0 1.3'),
 lock=(3.6,'V D6 0 -9 .2 1.6; V A5 .22 -8 -.2 1.8; V Fs5 .47 -7 .1 2.0; V D4 .78 -4 0 2.8; V A4 .785 -9 -.1 2.6'),
 unlock=(4.4,'B D5 0 -13 0 3.4 a.9 z1.9; B A5 .3 -17 .3 3.2 a1.0 z1.7; V D4 0 -6 0 3.0; V A4 .19 -7 -.25 2.8; V D5 .38 -7 .2 2.8; V Fs5 .58 -7 -.1 2.6; V A5 .83 -8 .15 2.4; V E6 1.16 -11 0 2.0'),
 wrong=(1.0,'V E4 0 -3 -.1 .28 z.2 h1400; V D4 .15 -3 .1 .40 z.3 h1400')),lambda n:Mix(.22).play(f'V {n} 0 0 0 .2 z.13'))
finally: Mix.room=O
