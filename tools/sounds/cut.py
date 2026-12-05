import numpy as np, sys, os
from scipy.io import wavfile
from scipy.signal import butter, sosfiltfilt, resample_poly
# Makes Sources/FactoryScenes/Sounds from the original recordings (Sounds/SOURCES.md). Usage: put the originals,
# converted to mono 44.1 kHz WAV and named by their BigSoundBank id (0276.wav, …; the dove as dove.wav), in <dir>/mono,
# then `python3 cut.py <dir>` (numpy, scipy) writes WAVs to <dir>/out; encode each with
# `afconvert -f caff -d aac -b 64000 x.wav x.caf`.
S=sys.argv[1]; M=S+"/mono/"; O=S+"/out/"
SR=44100
def load(n): sr,x=wavfile.read(M+n+".wav"); return x.astype(np.float32)/32768
def seg(n,a,b): x=load(n); return x[int(a*SR):int(b*SR)].copy()
def hp(x,f): return sosfiltfilt(butter(2,f,'highpass',fs=SR,output='sos'),x)
def lp(x,f): return sosfiltfilt(butter(4,f,'lowpass',fs=SR,output='sos'),x)
def rate(x,r):  # play r times as fast (pitch up by r)
    from fractions import Fraction
    fr=Fraction(r).limit_denominator(40); return resample_poly(x,fr.denominator,fr.numerator)
def fade(x,i=0.008,o=0.05):
    x=x.copy(); a=max(1,int(i*SR)); b=max(1,int(o*SR))
    x[:a]*=np.linspace(0,1,a); x[-b:]*=0.5+0.5*np.cos(np.linspace(0,np.pi,b)); x[0]=0; x[-1]=0; return x
def peak(x,db=-1): return x/np.abs(x).max()*10**(db/20)
def rms(x,db): return x/np.sqrt(np.mean(x**2))*10**(db/20)
def gate(x,thr_db=-40):
    # quiet the hiss between events a little (a soft expander), so the background of a field recording doesn't hiss
    env=np.sqrt(np.convolve(x**2,np.ones(441)/441,'same')); t=np.abs(x).max()*10**(thr_db/20)
    g=np.clip(env/t,0.25,1.0); return x*np.convolve(g,np.ones(882)/882,'same')
def cat(*parts,gap=0.0):
    out=[]
    for p in parts: out+= [p, np.zeros(int(gap*SR))]
    return np.concatenate(out[:-1])
def loop(x,X=1.0):
    n=int(X*SR); L=len(x)-n; y=x[:L].copy(); w=np.linspace(0,1,n)
    y[:n]=x[:n]*np.sqrt(w)+x[L:L+n]*np.sqrt(1-w); return y
clips={}
# island
for k,(a,b) in enumerate([(0.32,0.72),(0.74,1.16),(1.84,2.14),(18.25,19.12),(5.62,6.30)]):
    clips[f"quack{k+1}"]=peak(fade(gate(hp(seg("0276",a,b),300)),0.006,0.05))
for k,(a,b) in enumerate([(0.18,0.60),(1.40,1.92),(3.75,4.62),(4.97,5.44)]):
    clips[f"honk{k+1}"]=peak(fade(hp(seg("0969",a,b),120),0.004,0.04))
clips["burner1"]=peak(fade(lp(rate(hp(seg("0930",3.52,5.75),40),0.82),5000),0.12,0.6))
for k,(n,a,b) in enumerate([("1667",0.20,1.98),("1670",0.18,1.34),("1670",1.50,2.86)]):
    clips[f"chirp{k+1}"]=peak(fade(gate(hp(seg(n,a,b),1500),-35),0.01,0.08))
clips["takeoff1"]=peak(fade(hp(seg("1067",10.05,11.85),150),0.02,0.3))
clips["takeoff2"]=peak(fade(hp(seg("0840",0.05,1.10),150),0.01,0.15))
for k,(a,b) in enumerate([(0.98,2.98),(3.24,5.12),(5.50,7.22)]):
    clips[f"coo{k+1}"]=peak(fade(gate(hp(seg("dove",a,b),200),-35),0.02,0.1))
sq=lambda a,b: fade(hp(seg("1073",a,b),900),0.004,0.04)
clips["chatter1"]=peak(cat(sq(0.10,0.39),sq(0.53,1.09),gap=0.03))
clips["chatter2"]=peak(cat(sq(2.04,2.33),sq(2.46,2.90),sq(0.10,0.39),gap=0.03))
clips["chatter3"]=peak(cat(sq(7.16,7.71),sq(4.30,4.77),gap=0.04))
clips["rain1"]=peak(fade(seg("0124",27.4,32.4),0.5,1.3))
clips["plop1"]=peak(fade(hp(seg("1529",0.05,1.15),80),0.003,0.2))
for k,(a,b) in enumerate([(3.33,4.26),(4.96,5.96),(19.26,20.40),(20.74,21.55),(36.68,37.54),(0.13,1.30)]):
    clips[f"whistle{k+1}"]=peak(fade(gate(hp(seg("1162",a,b),900),-35),0.02,0.08))
# workfloor
for k,(n,a) in enumerate([("1734",2.0),("1734",6.3),("1734",10.7),("1734",30.2),("1734",44.0),("1733",7.6)]):
    clips[f"type{k+1}"]=peak(fade(hp(seg(n,a,a+2.5),200),0.01,0.12))
clips["click1"]=peak(fade(hp(seg("0029",1.52,1.72),300),0.002,0.03))
clips["click2"]=peak(fade(hp(seg("0029",0.17,0.56),300),0.002,0.03))
clips["click3"]=peak(fade(hp(seg("1742",0.08,0.30),300),0.002,0.03))
clips["phone1"]=peak(fade(seg("0253",0.0,1.62),0.002,0.12))
clips["coffee1"]=peak(fade(hp(seg("0301",3.0,8.5),60),0.4,0.8))
clips["spoon1"]=peak(fade(hp(seg("0410",4.20,4.60),300),0.002,0.08))
clips["spoon2"]=peak(fade(hp(seg("0410",5.62,6.40),300),0.002,0.08))
clips["printer1"]=peak(fade(hp(seg("0169",3.20,9.00),80),0.03,0.5))
for k,(a,b) in enumerate([(5.62,6.05),(17.82,18.10),(36.25,36.55),(46.62,47.00)]):
    clips[f"chair{k+1}"]=peak(fade(hp(seg("0666",a,b),120),0.004,0.06))
clips["stapler1"]=peak(fade(hp(seg("0009",0.90,1.15),200),0.002,0.05))
# the murmur: the steadiest 25 s of the restaurant, muffled as through glass, looped
x=load("3542"); w=int(SR*25); best=None
for a in range(0,len(x)-w,SR*2):
    s=x[a:a+w]; r=np.abs(s).max()/np.sqrt(np.mean(s**2))
    if best is None or r<best[0]: best=(r,a)
s=lp(hp(x[best[1]:best[1]+w],150),1800)
clips["murmur1"]=rms(loop(s,1.5),-22); print("murmur from", best[1]/SR, "crest", best[0])
for n,c in clips.items():
    c=np.clip(c,-1,1); wavfile.write(O+n+".wav",SR,(c*32767).astype(np.int16))
    print(n, "%.2fs"%(len(c)/SR), "peak %.2f"%np.abs(c).max())
