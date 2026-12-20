"""Small original synthesized effects. No external samples."""
from pathlib import Path
import numpy as np
import wave

dest=Path('godot/sound')
dest.mkdir(parents=True,exist_ok=True)
rate=24000
rng=np.random.default_rng(804)
for name,length in {'bell':4,'jump':.21,'slash':.24,'hurt':.31,'hit':.24,'feather':1.5,'guard':.8,'cast':.5}.items():
    t=np.arange(int(rate*length))/rate
    def tone(f,slide=0):
        return np.sin(2*np.pi*t*(f+slide*t/2))
    wind=np.convolve(rng.normal(0,1,len(t)),np.ones(13)/13,'same')
    if name=='bell':
        v=sum(level*tone(181*q)*np.exp(-t*decay) for level,q,decay in [(1,1,1.1),(.55,1.012,.92),(.48,2.73,1.8),(.3,4.17,2.1),(.22,6.3,2.8),(.2,8.7,5)])
    elif name=='feather':
        v=sum(tone(f)*np.exp(-6*(t-i*.11))*(t>i*.11) for i,f in enumerate([587,880,1174,1760]))
    elif name=='slash': v=wind*np.sin(np.pi*t/length)**3+.05*tone(1350,-4100)
    elif name=='jump':v=(wind+.11*tone(320,1380))*np.exp(-7*t)
    elif name=='guard':v=(tone(1185)+tone(1866)+tone(2422))*np.exp(-7*t)
    elif name=='cast':v=(wind+.3*tone(620,-985))*np.exp(-4*t)
    else:v=(wind*2+tone(200 if name=='hit' else 124,-570))*np.exp(-17*t)
    v*=np.minimum(1,t/.004)*np.minimum(1,(length-t)/.025)
    with wave.open(str(dest/(name+'.wav')),'wb') as f:
        f.setparams((1,2,rate,0,'NONE','not compressed'))
        f.writeframes((v*18000/max(abs(v))).astype('<i2').tobytes())
