// Terrain lighting for the same 40 m grid used by flight physics. RGB =
// elevation, daylight along the sun axis, visibility above the local horizon.
import { PNG } from "pngjs";
import { readFileSync, writeFileSync } from "node:fs";
import { resolve } from "node:path";
const folder=resolve(import.meta.dirname,"../../game/world");
const raw=readFileSync(resolve(folder,"height.bin"));
const n=385;
if(raw.length!==n*n*4)throw Error("Expected the campaign height field");
const sample=(x,z)=>raw.readFloatLE((Math.max(0,Math.min(384,Math.round(z)))*n+Math.max(0,Math.min(384,Math.round(x))))*4);
const out=new PNG({width:n,height:n});
const byte=v=>Math.round(Math.max(0,Math.min(1,v))*255);
for(let z=0;z<n;z++)for(let x=0;x<n;x++){
  let h=sample(x,z);
  let dx=(sample(x+1,z)-sample(x-1,z))*.0125;
  let dz=(sample(x,z+1)-sample(x,z-1))*.0125;
  let sun=(.47*dx+.88*dz+.29)/Math.sqrt(1+dx*dx+dz*dz);
  let horizon=-1;
  for(let k=1;k<75;k++){
    let s=(sample(x-.47*k,z-.88*k)-h)/(40*k);
    horizon=Math.max(horizon,s);
  }
  let o=4*(z*n+x);
  out.data[o]=byte(Math.sqrt(Math.max(h,0)/1350));
  out.data[o+1]=byte(.38+.57*sun);
  out.data[o+2]=byte((.36-horizon)*2.8);
  out.data[o+3]=255;
}
writeFileSync(resolve(folder,"relief.png"),PNG.sync.write(out,{colorType:2}));

// Instanced groups of wave-cut shoreline rocks, with the exact diagonal used
// by Islands.surface. Generate positions offline so a playthrough never consumes
// gameplay RNG or pays to scatter geometry each time it starts.
let state=4317;
const rnd=()=>((state=Math.imul(state,1664525)+1013904223>>>0)/4294967296);
function ground(x,z){
  const u=x/40+192,v=z/40+192,i=Math.floor(u),j=Math.floor(v);
  const a=u-i,b=v-j;
  return a+b<1 ? sample(i,j)*(1-a-b)+sample(i+1,j)*a+sample(i,j+1)*b :
    sample(i+1,j+1)*(a+b-1)+sample(i+1,j)*(1-b)+sample(i,j+1)*(1-a);
}
const groups=new Map();
for(let j=0;j<23100;j++){
  let x=rnd()*12300-6150,z=rnd()*12300-6150;
  let y=ground(x,z);
  if(y < -2.3 || y > 8.5)continue;
  let heading=6.283*rnd(), r=4.5+rnd()*8;
  let count=3+Math.floor(6*rnd());
  let key=Math.floor(x/1400)+Math.floor(z/1400)*16;
  let batch=groups.get(key)||[];
  for(let k=0;k<count;k++){
    let radius=r/(1+k*.46),sx=x+Math.sin(heading)*r*k*.71+(rnd()-.5)*r;
    let sz=z+Math.cos(heading)*r*k*.71+(rnd()-.5)*r;
    let sy=ground(sx,sz);
    if(sy<-radius*.28 || sy>14.)continue;
    let a=heading+rnd()*.94,b=Math.sin(a),c=Math.cos(a);
    let w=radius*(.46+rnd()*.52),h=radius*(.32+rnd()*.44);
    batch.push(c*radius,0,-b*w,sx,0,h,0,sy-.24*h,b*radius,0,c*w,sz);
  }
  if(batch.length)groups.set(key,batch);
}
let data=[];
for(const batch of groups.values())data.push(batch.length/12,...batch);
writeFileSync(resolve(folder,"littoral.bin"),Buffer.from(Float32Array.from(data).buffer));
console.log(groups.size,"coast cells,",(data.length-groups.size)/12,"outcrops");
