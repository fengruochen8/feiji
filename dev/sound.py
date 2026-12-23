import numpy as np, wave
from pathlib import Path
p=Path(__file__).resolve().parents[1]/'game/audio'
rng=np.random.default_rng(8)
rate=24000
duration=4
t=np.arange(rate*duration)/rate
f=np.fft.rfftfreq(len(t),1/rate)
def noise(low,high):
 v=np.fft.rfft(rng.normal(size=t.shape))*np.exp(-(f/high)**2)*(1-np.exp(-(f/low)**2))
 a=np.fft.irfft(v);return a/np.std(a)
def save(n,a):
 with wave.open(str(p/(n+'.wav')),'w') as w:
  w.setparams((1,2,rate,len(t),'NONE','NONE'))
  w.writeframes((a/np.max(abs(a))*30000).astype('<i2').tobytes())
def s(f):return np.sin(2*np.pi*f*t)
save('motor',noise(42,220)*.84+.52*noise(93,680)+s(76)*.31+s(151)*.16+s(303)*.11+s(757)*.045+s(762)*.035+noise(755,2100)*.14)
save('wind',noise(76,820)+noise(2100,5100)*.16+noise(20,180)*.45)
