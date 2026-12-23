/*
 * Offline Ply2D vegetation bakery.
 *
 * Creates a 8 x 8 atlas that deliberately matches the existing grove mesh
 * UVs (64 x 80 px per cell).  The game keeps its very cheap Godot billboards;
 * this file uses Ply2D's volume builder and inverse-mapped sprite-stack
 * rasterizer to give those billboards real voxel crowns.
 *
 * Run from SkyAssault: node dev/ply/land.mjs
 */
import { PNG } from "pngjs";
import {
  createStage, createVolume, drawVolumeInverse, makeLight,
} from "ply2d";
import { writeFileSync } from "node:fs";
import { resolve } from "node:path";

const CELL_W = 64;
const CELL_H = 80;
const COLS = 8;
const ROWS = 8;
const atlas = new PNG({ width: CELL_W * COLS, height: CELL_H * ROWS });

// The rows intentionally track the old warm/maple, spruce and shadow groups.
// Six shades at most keeps a crown readable at a 640x360 game resolution.
const palettes = [
  [[34, 83, 91], [52, 124, 119], [93, 163, 136], [147, 204, 158]],
  [[117, 40, 71], [170, 53, 66], [219, 83, 57], [244, 139, 65]],
  [[103, 37, 67], [172, 52, 72], [231, 99, 65], [249, 165, 75]],
  [[119, 65, 38], [177, 94, 43], [222, 137, 54], [249, 190, 88]],
  [[91, 42, 74], [145, 62, 98], [191, 96, 116], [225, 143, 142]],
  [[17, 64, 69], [29, 99, 91], [51, 135, 111], [120, 178, 151]],
  [[46, 35, 83], [78, 50, 112], [115, 73, 139], [158, 106, 165]],
  [[48, 71, 72], [72, 111, 103], [111, 153, 132], [172, 195, 165]],
];

const bark = [82, 46, 45];
const darkBark = [52, 43, 53];
const identity = [1, 0, 0, 0, 1, 0, 0, 0, 1];

function rand(seed) {
  // Tiny deterministic generator: variants are stable across every rebake.
  let x = (seed + 1) * 0x9e3779b1;
  return () => {
    x ^= x << 13; x ^= x >>> 17; x ^= x << 5;
    return (x >>> 0) / 0xffffffff;
  };
}

function tree(row, variant) {
  const r = rand(row * 19 + variant * 7);
  // Every palette contains a few fir silhouettes, so forests read as mixed
  // stands instead of a field of identical round crowns.
  const pine = row===5 || variant===2 || variant===6 || variant===7 || (row===0 && variant===3);
  const v=createVolume(38,38,60,{name:`ply-grove-${row}-${variant}`});
  const p=palettes[row];
  v.fillCylinder(18.5,18.5,0,36,pine?1:1.5,pine?darkBark:bark);
  if(pine){
    // Tapered, overlapping boughs with asymmetric skirts. No detached single needles.
    const width=.8+r()*.23, skew=r()*.08-.04;
    for(let tier=0;tier<7;tier++){
      let bottom=9+tier*6, height=18-tier, radius=(14-tier*1.72)*width;
      for(let y=3;y<35;y++)for(let x=3;x<35;x++){
        let dx=x-18.5+skew*bottom,dy=y-18.5;
        let a=Math.atan2(dy,dx), d=Math.hypot(dx,dy);
        let branch=Math.sin(a*9+tier*2.2+variant)*.11+Math.sin(a*5-tier)*.12;
        let tip=radius*(1+branch);
        if(d>tip)continue;
        let f=d/tip, hem=bottom+Math.floor((1.-f)*5-branch*8);
        for(let z=hem;z<=bottom+height*(1-f*.90);z++){
          let side=.57-dx*.035-dy*.014+tier*.082+branch;
          let shade=z-hem<2?0:side>.98?3:side>.63?2:1;
          v.set(x,y,z,p[shade]);
        }
      }
    }
  }else{
    // Offset limb groups split up the outline and form connected highlight masses.
    let base=21+r()*4;
    v.fillSphere(18.5,18.5,base+8,11,p[0]);
    const bend=r()*6-3;
    for(let tier=0;tier<5;tier++){
      let n=8-tier;
      for(let k=0;k<n;k++){
        let a=k*2*Math.PI/n+tier*.75+variant;
        let arm=(12-tier*2.3)*(.68+r()*.37);
        let x=18.5+Math.cos(a)*arm+bend*tier*.25,y=18.5+Math.sin(a)*arm;
        let z=base+tier*5.3+r()*6, size=4.4+r()*2.25;
        let lit=Math.max(0,Math.min(2,Math.floor(tier*.52+(18-x)*.057+r()*.75)));
        v.fillSphere(x,y,z,size,p[lit]);
        for(let l=0;l<4;l++){
          let theta=a+l*1.61;
          v.fillSphere(x+Math.cos(theta)*size*.62-.65,y+Math.sin(theta)*size*.56,z+size*(.28+r()*.6),size*(.38+r()*.31),p[Math.min(3,lit+(l%3?1:0))]);
        }
      }
    }
  }
  return v.build({normals:true,pivot:[18.5,18.5,0]});
}

function bakeCell(row,variant){
  const stage=createStage(92,108);
  stage.clearFull(0);
  const yaw=(variant-3.5)*.127;
  const c=Math.cos(yaw),s=Math.sin(yaw), spread=1.49;
  const rotation=[c*spread,-s*spread,0,s*spread,c*spread,0,0,0,1];
  drawVolumeInverse(stage,tree(row,variant),{
    M:rotation,bx:-18.5*spread*(c-s),by:-18.5*spread*(s+c),bz:0,partId:1
  },{
    originX:46,originY:84,squash:.57,lift:1.10,
    light:makeLight([-.64,-.19,.76],.57,{ambient:.96}),planeHysteresis:.12
  });
  const out=Buffer.alloc(CELL_W*CELL_H*4);
  for(let y=0;y<CELL_H;y++)for(let x=0;x<CELL_W;x++){
    const px=stage.buf32[(y+11)*stage.aw+(x+14)];
    out.writeUInt32LE(px>>>0,(y*CELL_W+x)*4);
  }
  return out;
}

for (let row = 0; row < ROWS; row++) for (let col = 0; col < COLS; col++) {
  const cell = bakeCell(row, col);
  for (let y = 0; y < CELL_H; y++) {
    cell.copy(atlas.data, ((row * CELL_H + y) * atlas.width + col * CELL_W) * 4, y * CELL_W * 4, (y + 1) * CELL_W * 4);
  }
}

const target = resolve(import.meta.dirname, "../../game/world/ply_grove.png");
writeFileSync(target, PNG.sync.write(atlas, { colorType: 6, inputHasAlpha: true }));
console.log(`Ply2D grove atlas written: ${target}`);

// A second, deliberately sparse bake for the sky.  These are actual shallow
// Ply2D voxel volumes viewed side-on, not shader noise: one stable cloud bank
// is cheaper and calmer than filling the flight sky with animated fragments.
const cloudPng = new PNG({width:896,height:224});
const cloudStage = createStage(cloudPng.width, cloudPng.height);
cloudStage.clearFull(0);
// Place private volume origins in *projected pixels*. Their apparent elevation
// matches the cylindrical sky's 225 pixels/radian, even with vertical squash.
const anchors = [
  [42,120],[133,189],[197,91],[277,161],[352,73],
  [437,190],[522,153],[604,110],[684,184],[758,56],[843,147],
  [100,23],[303,56],[472,85],[672,33],[793,108]
];
for (let i=0;i<anchors.length;i++) {
  const r=rand(i+91), [x,y]=anchors[i];
  const clay=createVolume(76,16,24);
  for(let step=0;step<8;step++){
    const height=(.30+.70*Math.sin(Math.PI*step/7))*(6+r()*5);
    const cx=7+step*8.7,cy=7+r()*2;
    clay.fillSphere(cx,cy,height*.9,height,[168,179,199]);
    clay.fillSphere(cx-2,cy-2,height*1.24,height*.78,[234,235,239]);
  }
  clay.fillBox(3,6,0,72,10,2,[104,123,153]);
  drawVolumeInverse(cloudStage,clay.build({normals:true,pivot:[0,0,0]}),{
    M:identity,bx:x-38,by:y/.54-8,bz:1,partId:i+1
  },{
    originX:0,originY:0,squash:.54,lift:.86,
    light:makeLight([-.55,-.15,.70],.54,{ambient:.93}),planeHysteresis:.12
  });
}
for (let i = 0; i < cloudStage.buf32.length; i++) {
  const px = cloudStage.buf32[i], o = i * 4;
  cloudPng.data[o] = px & 255;
  cloudPng.data[o + 1] = (px >>> 8) & 255;
  cloudPng.data[o + 2] = (px >>> 16) & 255;
  cloudPng.data[o + 3] = (px >>> 24) & 255;
}
const cloudTarget = resolve(import.meta.dirname, "../../game/world/ply_vapor.png");
writeFileSync(cloudTarget, PNG.sync.write(cloudPng, { colorType: 6, inputHasAlpha: true }));
console.log(`Ply2D cloud bank written: ${cloudTarget}`);
