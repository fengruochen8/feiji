// Ply2D -> Godot GLES3. The strip is the only colour source at runtime.
// Cull hidden spans and merge coplanar opaque cells offline. This treats each
// slice as a slab rather than a plane, so even an edge-on roll has no gaps.
import { encodeStrip, decodeStripVolume } from 'ply2d';
import { PNG } from 'pngjs';
import fs from 'node:fs';
import assert from 'node:assert/strict';

const dest = new URL('../../game/ply/', import.meta.url);
fs.mkdirSync(dest, {recursive:true});
const write = (file,data) => fs.writeFileSync(new URL(file,dest),data);
const f32 = a => Buffer.from(new Float32Array(a).buffer);
const u32 = a => Buffer.from(new Uint32Array(a).buffer);

function shell(strip, dim, origin, unit) {
  // Godot axes X,Y,Z correspond to Ply2D x,z,-y (nose is -Z).
  const [w,l,h] = dim;
  const size = [w,h,l], step = [1,w,w*h];
  const occ = new Uint8Array(w*h*l);
  for (let z=0;z<l;z++) for (let y=0;y<h;y++) for(let x=0;x<w;x++)
    occ[x+w*(y+h*z)] = strip.data[4*((l-1-z)*w*h + y*w+x)+3] === 255;
  const positions=[], normals=[], indices=[];
  let area=0;
  for(let axis=0;axis<3;axis++) for(const sign of [-1,1]){
    const u=(axis+1)%3, v=(axis+2)%3;
    const width=size[u], height=size[v], mask = new Uint8Array(width*height);
    const normal=[0,0,0]; normal[axis]=sign;
    for(let depth=0;depth<size[axis];depth++){
      const edge=depth+sign<0 || depth+sign>=size[axis];
      for(let j=0;j<height;j++) for(let i=0;i<width;i++){
        const p=depth*step[axis]+j*step[v]+i*step[u];
        mask[j*width+i] = occ[p] && (edge || !occ[p+sign*step[axis]]);
      }
      for(let j=0;j<height;j++) for(let i=0;i<width;i++){
        const p=j*width+i;
        if(!mask[p]) continue;
        let a=1,b=1;
        while(i+a<width && mask[p+a]) a++;
        extend: while(j+b<height) {
          for(let k=0;k<a;k++) if(!mask[p+b*width+k]) break extend;
          b++;
        }
        for(let k=0;k<b;k++) mask.fill(0,p+k*width,p+k*width+a);
        area+=a*b;
        const base=positions.length/3;
        for(const [du,dv] of [[0,0],[a,0],[a,b],[0,b]]) {
          const xyz=[0,0,0];
          xyz[axis]=depth+(sign>0); xyz[u]=i+du; xyz[v]=j+dv;
          positions.push(...xyz.map((q,k)=>origin[k]+q*unit));
          normals.push(...normal);
        }
        // Godot uses clockwise front faces.
        for (const k of sign>0?[0,2,1,0,3,2]:[0,1,2,0,2,3]) indices.push(base+k);
      }
    }
  }
  const n=positions.length/3;
  assert(n>0 && indices.length===n*1.5 && positions.every(Number.isFinite));
  const data=Buffer.concat([u32([n]),f32(positions),f32(normals),u32(indices)]);
  return {data, faces:n/4, area};
}

export function exportStack(volume, unit, center) {
  const {slices,manifest:m}=encodeStrip(volume,{normals:false,materials:false,emissive:false});
  const [w,l,h]=m.size;
  const origin=[w,h,l].map((n,i)=>center[i]-unit*n/2);
  const png=PNG.sync.write(slices,{colorType:6});
  const restored=PNG.sync.read(png);
  const decoded=decodeStripVolume(restored,{w,l,h});
  assert.equal(decoded.occCount,m.voxels);
  assert.deepEqual(Buffer.from(encodeStrip(decoded,{normals:false}).slices.data),Buffer.from(slices.data));
  assert.ok(w*h<=4096);
  const cache=shell(restored,m.size,origin,unit);
  m.files={slices:m.name+'_slices.png'};
  m.godot={origin,unit,surface:m.name+'.bin',quads:cache.faces,area:cache.area};
  write(m.files.slices,png);
  write(m.godot.surface,cache.data);
  write(m.name+'.stack.json',JSON.stringify(m,null,2)+'\n');
  console.log(m.name, m.size.join('x'), m.voxels+' voxels',m.colors+' inks',cache.faces+'/'+cache.area+' quads');
}
