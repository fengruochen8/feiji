"""Rebuild the vertical V1.6 English feature from the Qingzhou recording."""
from pathlib import Path
import subprocess as sp
import wave
import numpy as np

root=Path(__file__).resolve().parents[2]
qa=root/'artifacts/v16/shorts'
source=root/'artifacts/v16/qa/sortie1.mp4'
out=root/'release/Shorts/05_English_Interface_Sortie.mp4'
qa.mkdir(parents=True,exist_ok=True)
# Each entry is a piece of the unretimed capture. Damage and result come
# from the game's own final results panel. Retain the final HUD separately.
cuts=[
 (1.52,5.98,1,'14 JETS. NO DAMAGE?'),
 (10.64,13.35,2,'MISSILE LOCK'),
 (22.05,25.25,3,'BACK TO GUNS'),
 (29.95,32.34,4,'OVER THE RIDGE'),
 (44.85,48.78,5,'FINAL WAVE'),
 (48.78,51.82,5,'LAST TARGET'),
 (52.22,55.13,6,'NOT A SCRATCH.')]
# Rebuild audio from the same original game assets. The Android screen
# recording contains no audio, so impacts and launch cues are edited here.
rate=48000
duration=sum(end-start for start,end,_,_ in cuts)
audio=np.zeros(int((duration+.12)*rate))
sounds={}
for wav in (root/'game/audio').glob('*.wav'):
    with wave.open(str(wav)) as r:
        arr=np.frombuffer(r.readframes(r.getnframes()),'<i2').astype(float)/32768.
        sounds[wav.stem]=np.interp(np.arange(0,len(arr),r.getframerate()/rate),np.arange(len(arr)),arr)
def play(name,t,vol,limit=100):
    j=round(t*rate)
    s=sounds[name][:min(len(audio)-j,int(limit*rate))].copy()
    if len(s)<4:return
    fade=min(700,len(s)//2)
    s[-fade:]*=np.linspace(1,0,fade)
    audio[j:j+len(s)]+=vol*s
play('score_battle',0,1.16,duration-.7)
result=duration-(cuts[-1][1]-cuts[-1][0])
for t in range(0,int(result),4):
    play('wind',t,.06,result-t)
    play('motor',t,.05,result-t)
audio[int((result-.15)*rate):int((result+.3)*rate)]*=np.linspace(1,.21,int((result+.3)*rate)-int((result-.15)*rate))
audio[int((result+.3)*rate):]*=.21
play('score_win',result,2.35)
events={'kill':[2.30,5.22,12.64,22.82,24.46,31.68,46.62,48.13,50.69],
        'lock':[2.80,10.67,23.35,45.00,47.16,48.84],
        'launch':[3.02,10.93,22.73,30.16,45.21,48.98],
        'burst':[1.56,4.24,22.08,23.56,46.99,49.69]}
pts=0
filters=[]
for i,(a,b,wave_id,title) in enumerate(cuts):
    for sound,hits in events.items():
        for t in hits:
            if a<=t<b:
                if sound=='burst':
                    for k in range(7): play('gun',pts+t-a+k*.097,.245)
                else:play(sound,pts+t-a,{'lock':.135,'kill':.335,'launch':.365}[sound],b-t+.12)
    crop='crop=660:720:310:0,scale=1080:1178:flags=neighbor,pad=1080:1350:0:86:0x0e1b34' if wave_id==6 else 'crop=472:590:404:124,scale=1080:1350:flags=neighbor'
    filters.append(f'[0:v]trim=start={a}:end={b},setpts=PTS-STARTPTS,fps=60,{crop},setsar=1[cut{i}]')
    pts+=b-a
audio=np.tanh(audio*1.55)*.92
audio[:220]*=np.linspace(0,1,220)
audio[-15000:]*=np.linspace(1,0,15000)
track=qa/'feature_mix.wav'
with wave.open(str(track),'wb') as r:
    r.setparams((1,2,rate,0,'NONE','not compressed'))
    r.writeframes((audio*32767).astype('<i2').tobytes())
base=''.join('[cut%d]'%i for i in range(len(cuts)))+f'concat=n={len(cuts)}:v=1:a=0,pad=1080:1920:0:274:0x0d192e'
draw=['drawbox=x=0:y=264:w=1080:h=10:color=0xffb048:t=fill',
      'drawbox=x=0:y=1624:w=1080:h=8:color=0x63efd9:t=fill']
def label(words,size,x,y,color,cond='1',face='consolab'):
    draw.append(f"drawtext=fontfile='C\\:/Windows/Fonts/{face}.ttf':text='{words}':fontsize={size}:x={x}:y={y}:fontcolor=0x{color}:shadowcolor=0x050918:shadowy=4:enable='{cond}'")
label('SKY ASSAULT',46,68,69,'ffbd54')
label('PIXEL AIR COMBAT',37,657,74,'92abae')
label('ANDROID  /  CHILL',35,64,1698,'87a4cd')
for i in range(5):
    draw.append(f'drawbox=x={64+i*190}:y=1657:w=174:h=10:color=0x344e71:t=fill')
pts=0
for i,(a,b,wave_id,title) in enumerate(cuts):
    cond=f'gte(t,{pts:.2f})*lt(t,{pts+b-a+.002:.3f})'
    if wave_id==6:cond=f'gte(t,{pts-.018:.2f})'
    label(title,106 if i!=0 else 101,60,137,'fff3cf' if i<6 else 'ffbd54',cond,'impact')
    label(f'WAVE 0{wave_id} / 05' if wave_id<6 else '3 STARS / 49.8s',37,620,1697,'7cebd6',cond)
    for k in range(min(wave_id,5)):
        draw.append(f"drawbox=x={64+k*190}:y=1657:w=174:h=10:color=0xffbc59:t=fill:enable='{cond}'")
    pts+=b-a
filters.append(base+','+','.join(draw)+'[v]')
def ff(*args):
    sp.run(['ffmpeg','-hide_banner','-loglevel','error','-y',*args],check=True,cwd=root)
ff('-i',source,'-i',track,'-filter_complex',';'.join(filters),'-map','[v]','-map','1:a',
   '-c:v','libx264','-threads','6','-preset','veryfast','-crf','17','-pix_fmt','yuv420p',
   '-c:a','aac','-b:a','160k','-movflags','+faststart','-shortest',out)
ff('-xerror','-i',out,'-f','null','-')
ff('-i',out,'-vf','fps=1/3,scale=270:480,tile=4x2:padding=3','-frames:v','1',qa/'feature.png')
print('Feature ready',out.stat().st_size)
