"""Original short arcade cues, 24 kHz mono PCM. Rebuild with Python + NumPy."""
from pathlib import Path
import numpy as np, wave
folder=Path(__file__).resolve().parents[1]/'game/audio'
rng=np.random.default_rng(1138)
sr=24000
def signal(name,d,build):
    t=np.arange(int(sr*d))/sr
    def osc(hz,k=0): return np.sin(2*np.pi*(hz*t+.5*k*t*t))
    def noise(low,high):
        f=np.fft.rfftfreq(t.size,1/sr)
        raw=np.fft.rfft(rng.normal(0,1,t.size))
        a=np.fft.irfft(raw*np.exp(-(f/high)**2)*(1-np.exp(-(f/low)**2)),n=t.size)
        return a/np.std(a)
    a=build(t,osc,noise)*np.minimum(1,t/.002)*np.minimum(1,(d-t)/.015)
    a=np.tanh(a*.76)
    with wave.open(str(folder/(name+'.wav')),'wb') as w:
        w.setparams((1,2,sr,t.size,'NONE','NONE'))
        w.writeframes((a/max(abs(a))*25800).astype('<i2').tobytes())
signal('gun',.19,lambda t,o,n:(o(165,-820)+n(80,1200)*1.3)*np.exp(-t*29)+n(540,6900)*np.exp(-t*68))
signal('hit',.16,lambda t,o,n:(n(430,4800)+o(678,-2200)*.35)*np.exp(-t*19))
signal('launch',1.18,lambda t,o,n:(n(93,900)+.54*n(620,4600)+o(240,600)*.18)*np.exp(-t*3.6)+o(98,-52)*np.exp(-t*6))
signal('kill',1.42,lambda t,o,n:n(35,220)*np.exp(-t*2.9)+n(128,2600)*np.exp(-t*6.7)+n(55,390)*np.exp(-abs(t-.19)*11)+o(89,-87)*np.exp(-t*4.5))
signal('hurt',.47,lambda t,o,n:(o(140,-290)+n(71,400)+.32*n(700,2400))*np.exp(-t*9))
signal('lock',.3,lambda t,o,n:np.where(t<.107,o(832),o(1248))*(np.exp(-t*28)+np.exp(-abs(t-.126)*23)))
signal('alert',.47,lambda t,o,n:(o(540)+o(680)*.35)*(np.exp(-t*18)+np.exp(-abs(t-.23)*20)))
