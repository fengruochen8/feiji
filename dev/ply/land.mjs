/*
 * Offline Ply2D vegetation bakery.
 *
 * Creates a 8 x 8 atlas that deliberately matches the existing grove mesh
 * UVs (32 x 40 px per cell).  The game keeps its very cheap Godot billboards;
 * this file uses Ply2D's volume builder and inverse-mapped sprite-stack
 * rasterizer to give those billboards real voxel crowns.
 *
 * Run from SkyAssault: node dev/ply/land.mjs
 */
import { PNG } from "pngjs";
import {
  createStage, createVolume, drawVolumeInverse, applyOutlines, makeLight,
} from "ply2d";
import { writeFileSync } from "node:fs";
import { resolve } from "node:path";

const CELL_W = 32;
const CELL_H = 40;
const COLS = 8;
const ROWS = 8;
const atlas = new PNG({ width: CELL_W * COLS, height: CELL_H * ROWS });

// The rows intentionally track the old warm/maple, spruce and shadow groups.
// Six shades at most keeps a crown readable at a 320x180 game resolution.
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
  const pine = row === 5 || variant === 2 || variant === 6 || (row === 0 && variant === 7);
  const v = createVolume(18, 18, 30, { name: `ply-grove-${row}-${variant}` });
  const trunkH = pine ? 16 : 15 + Math.floor(r() * 2);
  v.fillCylinder(8.5, 8.5, 0, trunkH, pine ? .90 : 1.12, pine ? darkBark : bark);
  // Small exposed boughs make the volume legible without busy leaf speckle.
  v.fillBox(6, 8, Math.max(5, trunkH - 4), 11, 9, trunkH - 2, bark);
  const p = palettes[row];
  if (pine) {
    // Three overlapping skirts, each with a slightly irregular hem.
    // No isolated voxels or disconnected needles.
    for(const [bottom,top,rad] of [[9,19,6.55],[14,24,5.1],[19,29,3.8]]){
      for(let z=bottom;z<=top;z++){
        const h=(z-bottom)/(top-bottom);
        for(let x=1;x<17;x++)for(let y=1;y<17;y++){
          const dx=x-8.5, dy=y-8.5;
          const rim=.61*Math.cos(5*Math.atan2(dy,dx)+variant);
          if(Math.hypot(dx,dy)<.93+(rad+rim-.93)*(1-h)){
            const shade=z<bottom+2 ? 0 : (z>23 ? 3 : z>16?2:1);
            v.set(x,y,z,p[shade]);
          }
        }
      }
    }
  } else {
    // Branches group into broad lit and shaded clumps. Lateral variation
    // distinguishes maples and birch, with a continuous dark underside.
    const crownBase=14+Math.floor(r()*3);
    v.fillSphere(8.5,8.5,crownBase+1,5.4,p[0]);
    for(let tier=0;tier<3;tier++){
      const n=6-tier, radius=4.8-tier*1.12;
      for(let k=0;k<n;k++){
        const angle=k*2*Math.PI/n + .58*tier + variant;
        const x=8.5+Math.cos(angle)*radius, y=8.5+Math.sin(angle)*radius;
        const z=crownBase+tier*3.7+r()*2.9;
        const size=2.6+r()*1.3;
        v.fillSphere(x,y,z,size,p[tier]);
        if((k+variant)%3!==1)v.fillSphere(x-.4,y-.7,z+1.55,size*.81,p[tier+1]);
      }
    }
    v.fillSphere(8.5+(r()-.5)*3,8.5,crownBase+10,2.8,p[3]);
  }
  return v.build({ normals: true, pivot: [8.5,8.5,0] });
}

function bakeCell(row, variant) {
  const stage = createStage(44, 52);
  stage.clearFull(0);
  const yaw = ((variant - 3.5) * .098) + (row === 5 ? .22 : 0);
  const c = Math.cos(yaw), s = Math.sin(yaw);
  // The existing billboard mesh has a deliberately wide crown aspect.  Match
  // that silhouette here instead of making every distant tree look like a pin.
  const spread = 1.53;
  const rotation = [c * spread, -s * spread, 0, s * spread, c * spread, 0, 0, 0, 1];
  drawVolumeInverse(stage, tree(row, variant), {
    M: rotation, bx: -8.5 * spread, by: -8.5 * spread, bz: 0, partId: 1,
  }, {
    originX: 22, originY: 43, squash: .70, lift: 1.0,
    light: makeLight([-.48, -.37, .80], .70, { ambient: .96 }),
    planeHysteresis: .12,
  });
  applyOutlines(stage, { outlineCol: 0xFF1B1820, creaseCol: 0xFF2A2630, creaseDepth: 5.0 });
  const out = Buffer.alloc(CELL_W * CELL_H * 4);
  // Center-crop the fixed private stage.  Its ground line ends at y=39.
  for (let y = 0; y < CELL_H; y++) for (let x = 0; x < CELL_W; x++) {
    const px = stage.buf32[(y + 5) * stage.aw + (x + 6)];
    const i = (y * CELL_W + x) * 4;
    out[i] = px & 255;
    out[i + 1] = (px >>> 8) & 255;
    out[i + 2] = (px >>> 16) & 255;
    out[i + 3] = (px >>> 24) & 255;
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
