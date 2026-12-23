// Original Stormwing and the opposing squadrons. Units match airframe.gd,
// including the two nozzles, trail anchors, and the escort's flight path.
import {createVolume} from 'ply2d';
import {parseObjToVolume} from 'ply2d/importers/obj';
import {readFileSync} from 'node:fs';
import {exportStack} from './stack.mjs';
const source = ext=>readFileSync(new URL('../../art/jet/stormwing.'+ext,import.meta.url),'utf8');
const rgb = hex => hex.match(/../g).map(n=>parseInt(n,16));
const palette = s=>s.split(' ').map(rgb);
const [ink,navy,blue,sky,white,shine,red,amber,light,hot]=palette(
  '141531 29305b 4c6395 86ade1 dceefc fff8dd ff392f ff9c26 ffe666 ff6521');
const band=(p,a,b)=>p>=a && p<b;

function sample(name,w,l,h,unit,center,paint) {
  const stack=createVolume(w,l,h);
  for(let j=0;j<h;j++) for(let k=0;k<l;k++) for(let i=0;i<w;i++){
    const x=(i+.5-w/2)*unit+center[0], y=(j+.5-h/2)*unit+center[1], z=(l/2-.5-k)*unit+center[2];
    const color=paint(Math.abs(x),y,z,x,i,k,j);
    if(color)stack.set(i,k,j,color);
  }
  exportStack(stack.build({name,normals:false}),unit,center);
}

// Keep the original authored OBJ as a watertight silhouette, then hand-paint
// connected areas in voxel coordinates. No high-frequency world-space noise.
// Preserve physical span while keeping all layers inside a 4096-wide texture.
const resolution=122;
const body=parseObjToVolume(source('obj'),{mtl:source('mtl'),fill:true,resolution,colors:0,normals:false});
const pitch=14.549/(resolution-.001);
sample('stormwing',body.w,body.l,body.h,pitch,[0,.885,-.7255],(x,y,z,s,i,k,j)=>{
  const idx=i+body.w*k+j*body.strideZ;
  if(!body.voxId[idx])return;
  if(x<.81 && z<-.15 && y>1.06) {
    if(y<1.22)return navy;
    if(z>-.74 || band(z,-3.95,-3.67))return navy;
    if(s<-.07 && y>1.53 && z< -1.8)return shine;
    return y>1.55?light:y>1.35?amber:hot;
  }
  if(y>1.15 && z>3 && x>.56){
    if(y>2.63)return red;
    if(y>2.31)return shine;
    if(z<4.05 || band(z-y*.38,3.86,4.18))return white;
    return z<5.18?blue:navy;
  }
  if(z>5.55 && x<1.49 && y<.48){
    const r=Math.hypot(x-.79,y+.22);
    if(z>6.28)return r<.31?light:r<.49?hot:ink;
    return y>.16?blue:navy;
  }
  if(x>1.65 && z<=3.42){
    if(y<-.21)return ink;
    const d=x-.23*z;
    if(d>5.37)return red;
    if(d>5.04)return shine;
    if(d>4.68)return red;
    const flap=z+(x-2.6)*.18;
    if(flap>2.94)return y<-.04?navy:sky;
    if(flap>2.28)return x<2.6?sky:navy;
    if(flap>1.95)return white;
    if(y<-.08)return blue;
    if(x<2.48 && z<1.48)return z<-.98?sky:navy;
    if(z<x*.92-4.15)return shine;
    // A negative-space stepped chevron, broad ailerons and paired vanes.
    if(band(x,2.72,4.24) && band(z-.78*Math.abs(x-3.48),.32,.67))return white;
    if(z>x*.55-1.65 && x<4.28)return sky;
    if(band(d,3.05,3.43)&&z<.64)return blue;
    return white;
  }
  if(x>1.4 && z>3.42){
    if(z>5.52)return navy;
    if(z>5.1)return x>2.72?red:sky;
    return x+.45*z>4.83?white:blue;
  }
  if(y<-.24)return y<-.62?ink:navy;
  if(z< -5.43)return z< -7.12?navy:y>.38?white:sky;
  if(z>-.23 && x<.6 && y>.5){
    if(z<.5 || band(z,1.4,1.76) || band(z,3.08,3.45))return blue;
    return x<.23?white:navy;
  }
  if(x>1.1 && z>1.27)return y>.27?sky:navy;
  if(x>.87 && band(z,-1.65,.27) && y>.22)return z>-.2?sky:blue;
  if(x>.72 && band(z,2.2,3.84) && y>.3)return white;
  return y>.7?white:y>.12?sky:blue;
});

// Optional hardware has its own strip, so unequipping never exposes holes.
for(const missile of [false,true]){
  sample(missile?'rails':'pods',88,28,8,.13,[0,-.39,1.28],(x,y,z)=>{
    const station=missile?(x<4.69?4.28:5.10):2.85;
    const d=x-station, t=z-(missile?(station>4.7?1.8:1.35):.72);
    if(Math.abs(d)<.13 && Math.abs(t)<.46 && y>-.47)return navy;
    if(Math.abs(t)>(missile?1.22:.87))return;
    if(missile && t>.78 && Math.abs(d)<.23 && Math.abs(y+.40)<.1)return red;
    if(Math.hypot(d,y+.46)>(missile?.146:.192))return;
    return missile?(t<-.76 || t>.72?red:white):t<-.52?ink:t>.5?amber:blue;
  });
}

// High-contrast silhouettes matter most when only 8-20 pixels span a rival.
// Arranged from shadow to light, then recognition flash and turbine colours.
const squadrons={
  dart: '231535 7a2044 d92c49 ff5340 fff0cf ffb343 ffff95',
  crown:'210f31 740f38 c51c32 ff3a24 ffc32d ff8316 fff3a5',
  hunter:'201338 602867 a33b97 f65fb7 ffe1fc eb67fc ffd2ff',
  raider:'2f1530 8a2c37 e65920 ff9e24 fff1b8 ff5112 fff5a1',
  raven:'101636 20326a 2557b2 56aeef e4fbff 1ae0ff ceffff'
};
for(const [name,table] of Object.entries(squadrons)){
  const [dark,shadow,body,upper,tip,fire,core]=palette(table);
  const crown=name==='crown', raven=name==='raven', hunter=name==='hunter', raider=name==='raider';
  const span=crown?18:raven?18:hunter?15:raider?17:16.5;
  sample(name,72,68,24,.5,[0,2.5,0],(x,y,z)=>{
    const station=crown?3.25:raven?3:2.25;
    const burn=Math.hypot(x-station,y-.12);
    if(z>9.5 && burn<(16-z)*.39)return z<10.5?dark:burn<(16-z)*.28?core:fire;
    if(z>-.5 && z<=10 && burn<1.8)return y>1?body:shadow;
    // Canted tail fins. Crown adds a third gold-tipped vertical blade.
    if(crown && x<.68 && y>1.3 && y<8.45 && band(z,1+.54*y,9.25+.13*y))
      return y>5.3?tip:upper;
    if(y>0 && y<(crown?8:raven?6.5:hunter?5:7.25)
        && Math.abs(x-station-.47*y)<(crown?1.25:.96)
        && band(z,1.5+y*.56,10.5+y*.05))return y>4.2?tip:z<6?upper:body;
    if(z>=-16 && z<10){
      const r=Math.min(1,(z+16)/10.2);
      if(Math.hypot(x/3.2,(y-.48)/2.8)<r) {
        if(y>2.1 && z<2.25)return z<-.5?core:fire;
        if(y<-.6)return dark;
        return x<1 && y>1.6?tip:y>.6?upper:shadow;
      }
    }
    if(x>span)return;
    const q=x/span;
    const front=raven?-8+q*9+Math.max(0,q-.67)*11:
                crown?-10+q*15-(q>.74?4.8:0):
                hunter?-11+q*17:raider?-6+q*7:-9+q*14;
    const back=raven?11-5*q+Math.max(0,q-.68)*19:
               crown?10-6*q+(q>.75?3:0):
               hunter?11-q:raider?7.5-.8*q:9-2.5*q;
    const layer=y-(raven?1.5*q*q:crown?Math.max(0,q-.65)*6:.45-q*.63);
    if(z>=front && z<=back && Math.abs(layer)<(raider?1.59:1.41)-q*.37) {
      if(q>.79 || (q>.46 && q<.56 && (raven||crown)))return tip;
      if(layer<-.39)return shadow;
      if(z>back-1 || z<front+1)return upper;
      return q<.3?shadow:upper;
    }
    if(q<.62 && Math.abs(y)<.73 && z>6 && z<10+3*q)return q>.49?tip:body;
  });
}

const teal=rgb('19dfd1');
sample('missile',14,44,14,.225,[0,0,0],(x,y,z)=>{
  const radius=Math.hypot(x,y);
  if(radius<Math.min(.55,.14+(z+5)*.25)){
    if(z<-3 || band(z,1.2,1.9))return red;
    if(z>4.4)return hot;
    return y<-.2?sky:white;
  }
  const fin=Math.max(x,Math.abs(y));
  if(Math.min(x,Math.abs(y))<.14 && band(z,1.65+fin,4.4))return fin>1.12?red:blue;
});
sample('carrier',104,88,32,.76,[0,5.5,-1],(x,y,z)=>{
  const r=Math.min(5.7,1+(z+33)*.59,2+(31-z)*.26);
  if(band(z,-33,31) && Math.hypot(x,y)<r){
    if(z< -24 && band(y,.5,2.6))return navy;
    return y>1.43?white:y>-.72?teal:y>-2.6?blue:navy;
  }
  if(x<39 && Math.abs(y-2.9)<1.27-x*.018 && band(z,-14+.52*x,6+.164*x))
    return x>33?teal:y>2.65?white:sky;
  if(x<1.14 && y>1 && y<16 && band(z,13+.78*y,31))return y>12?white:teal;
  if(x<17 && Math.abs(y-14)<.84 && band(z,21+.36*x,29+.15*x))return x>13?teal:white;
  for(const d of [12,23])if(Math.hypot(x-d,y+.21)<2.68 && band(z,-6+.28*d,5+.28*d))
    return z< -4+.28*d?navy:y>0?sky:teal;
});
