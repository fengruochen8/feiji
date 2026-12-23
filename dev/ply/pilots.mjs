// Sky Assault crew. Original pixel portraits, goggles, flight jackets and sky panels.
// Coordinates are hand-placed in a 64-pixel grid. Bake with node dev/ply/pilots.mjs.
import { PNG } from 'pngjs'
import { writeFileSync } from 'node:fs'
const width=152,height=64,offset=44
let data,mirror
const colors=new Map()
function dot(x,y,c) {
  x=Math.round(x)+offset;y=Math.round(y)
  if (x<0||x>=width||y<0||y>=height)return
  if(mirror)x=width-1-x
  if (!colors.has(c)) colors.set(c,Buffer.from(c+'ff','hex'))
  colors.get(c).copy(data,(width*y+x)*4)
}
function rect(c,x,y,w,h){for(let j=0;j<h;j++)for(let k=0;k<w;k++)dot(x+k,y+j,c)}
function line(c,x,y,a,b){
  const n=Math.max(Math.abs(a-x),Math.abs(b-y))||1
  for(let i=0;i<=n;i++)dot(x+(a-x)*i/n,y+(b-y)*i/n,c)
}
function poly(c,...pts){
  for(let y=0;y<64;y++){
    const hits=[]
    for(let i=0;i<pts.length;i+=2){
      let j=(i+2)%pts.length
      const [x1,y1,x2,y2]=[pts[i],pts[i+1],pts[j],pts[j+1]]
      if((y1>y)!=(y2>y))hits.push(x1+(x2-x1)*(y-y1)/(y2-y1))
    }
    hits.sort((a,b)=>a-b)
    for(let i=0;i<hits.length;i+=2)for(let x=Math.ceil(hits[i]);x<=hits[i+1];x++)dot(x,y,c)
  }
  for(let i=0;i<pts.length;i+=2)line(c,pts[i],pts[i+1],pts[(i+2)%pts.length],pts[(i+3)%pts.length])
}
function sky(f){
  const p=f?['503e82','86559a','c9698c','f7887c','ffaf75','ffd783','ffdfab','fff5c1','ac557d','583770','30285b']:
    ['184378','205e9b','287fba','4ba6cf','77d1e2','b1e6e7','d7f6ec','fff4cb','669ec3','2f618c','183b6d']
  const X=mirror?72:77
  for(let y=0;y<64;y++)rect(p[Math.min(5,Math.floor(y/8))],-44,y,width,1)
  for(let y=0;y<64;y++)for(let x=-44;x<108;x++){
    if(y<40&&y%8<2&&(x+2*y)%4===0)dot(x,y,p[Math.floor(y/8)-1]||p[0])
    let r=(x-X)**2+(y-30)**2
    if(r<240)dot(x,y,r<172?p[7]:p[6])
  }
  for(const [x,y,w,h] of [[-47,15,28,4],[-30,18,36,3],[59,30,46,2],[82,16,35,5],[-47,33,56,6],[50,37,39,3],[-20,26,20,2],[70,9,15,1]]){
    rect(p[5],x,y,w,h)
    rect(p[6],x+4,y-1,w-5,2)
    if(h>2){rect(p[6],x+11,y-3,Math.floor(w*.46),3);rect(p[7],x+13,y-4,Math.floor(w*.25),1)}
    rect(p[6],x-6,y+h+1,w*.45,1)
  }
  for(let i=0;i<3;i++) {
    for(let x=-44;x<108;x++){
      const y=Math.round(44+8*i+5*Math.sin(x*.073+i*2)+3*Math.sin(x*.18)+Math.sin(x))
      rect(p[8+i],x,y,1,64-y)
      if(i===0&&x%6<3)dot(x,y,p[6])
    }
  }
  for(const [x,y] of [[82,19],[68,24],[-17,11]]) {
    line(p[6],x-24,y+8,x,y)
    line(p[6],x-24,y+10,x,y+2)
    poly('20325a',x-4,y-1,x-2,y,x+1,y-3,x+1,y-1,x+6,y-2,x+2,y,x+1,y+3,x-1,y+1,x-4,y+1)
    dot(x+2,y-1,p[7])
  }
}
function paint(f){
  const ink='10162f', navy='1c2947',steel='435780',light='9fbacf',white='fff6d2'
  const accent=f?'ff9e46':'44d9d2', edge=f?'fff090':'baffed', shade=f?'c44b3e':'238097'
  const skin=f?'ffd59c':'f7b579', soft=f?'f8a37e':'da805e',skinD=f?'ba5360':'a14645',chin=f?'81354c':'732f3d'
  const hair=f?'57203c':'111831', mid=f?'94334a':'21325a', high=f?'d34c49':'38507b',shine=f?'ff9656':'6489a5'
  const P=poly,L=line,R=rect
  // Hair silhouette, ear and neck
  if(f){
    P(ink,23,12,13,11,8,14,6,20,0,24,-6,23,-2,27,-9,33,-17,34,-11,37,-4,37,-12,41,-6,42,5,40,0,44,7,44,18,37,22,25)
    P(hair,21,14,12,13,9,16,7,21,-1,26,1,27,-8,34,-12,34,-6,36,2,34,-6,40,9,37,4,42,11,40,17,34)
    P(mid,17,14,12,14,8,21,4,25,7,24,0,31,-8,34,2,33,9,29,5,34,14,30)
    P(high,14,14,10,17,7,22,2,25,7,24,3,28,11,24,16,19)
    L(shine,12,15,9,19);L(shine,7,22,4,24)
    R(ink,12,16,6,10);R(accent,13,17,3,8);R(edge,13,17,2,4)
  }
  P(ink,19,37,22,21,44,21,41,43,43,56,23,54,23,42)
  P(chin,25,35,40,42,39,51,25,52);P(soft,26,38,32,45,39,48,38,53,25,48)
  // Flight suit, raised collar, straps and epaulettes
  P(ink,-4,63,1,57,13,52,9,43,21,41,32,49,40,49,44,44,53,46,49,52,62,57,67,63)
  P(navy,-1,63,3,58,19,52,32,54,45,50,60,58,64,63)
  P(steel,2,62,4,58,15,54,19,56,11,57,10,59,5,60,3,63)
  P(steel,46,52,60,59,63,63,57,62,55,58,48,55)
  P(ink,10,63,15,54,18,51,26,54,20,63);P(steel,13,63,18,53,23,55,18,63)
  P(ink,42,55,48,52,54,63,45,63);P(light,46,55,48,55,52,63,49,63)
  P(shade,12,45,20,43,32,51,40,50,45,46,50,47,44,57,34,62,18,54)
  P(accent,12,44,19,43,25,47,33,53,29,53,38,57,29,55,19,50,16,51)
  P(accent,40,52,46,47,50,47,46,49,45,53,40,55,43,52)
  L(edge,13,44,19,44);L(edge,20,45,26,49);L(edge,47,47,49,47)
  P(ink,17,53,26,55,34,60,39,58,45,56,43,63,22,63)
  P(steel,21,56,27,57,32,60,29,61,23,59);L(steel,38,61,42,59)
  R(light,13,59,7,4);R(navy,14,60,5,2);R(accent,55,60,4,2);R(accent,56,63,4,1)
  R(light,33,60,3,4);dot(34,60,white)
  // Head
  P(ink,14,28,16,15,23,8,39,5,49,11,52,19,50,28,50,32,52,35,50,36,49,41,44,46,39,48,32,46,24,41,20,41)
  P(skinD,21,25,25,13,44,13,49,20,48,32,50,34,48,38,48,40,44,44,40,46,34,45,25,40)
  P(soft,27,23,45,17,49,20,48,30,50,34,48,35,47,40,43,44,39,46,33,43,28,38)
  P(skin,30,21,45,18,48,21,47,28,48,30,48,33,46,33,45,36,47,36,47,39,44,42,40,44,36,43,31,39,28,34)
  P(soft,27,23,31,23,30,27,33,26,40,28,39,30,35,30,30,29,28,31)
  P(soft,44,26,47,24,48,29,46,30)
  R(soft,32,34,5,1);R(soft,44,30,1,4);R(skinD,44,34,2,1);dot(46,33,white)
  // Eyes, brows and smile
  P(hair,29,f?25:24,34,25,39,27,38,28,32,26,29,26)
  L(hair,44,27,48,25);if(!f)L(ink,44,28,47,26)
  P(ink,30,29,32,28,37,28,39,30,34,30,31,31)
  R(white,32,30,6,f?3:2);R(ink,35,29,3,f?4:3);R(f?'733748':'276384',35,31,2,f?2:1);dot(36,29,'ffffff')
  L(ink,44,29,48,28);R(ink,45,29,3,3);R(white,44,30,1,2);dot(46,29,white)
  if(f){L(ink,30,29,29,28);L(ink,44,29,48,27);dot(34,33,chin);dot(37,33,chin);R('ee8672',30,34,4,1);R('ee8672',46,33,2,1)}
  L(chin,38,38,41,39);L(chin,41,39,45,38);R(f?'df6563':soft,41,40,3,1)
  if(!f){L(soft,32,40,35,42);dot(37,42,skinD);dot(39,43,skinD);R(chin,39,38,4,1)}
  // Windblown hair
  if(f){
    P(ink,14,34,13,19,18,10,27,4,37,3,45,6,51,12,54,22,52,30,49,28,46,19,40,24,42,20,36,25,30,27,31,24,26,30,26,37,23,41,18,39)
    P(hair,15,32,15,18,20,10,29,5,38,5,45,8,50,13,52,22,51,26,46,17,42,20,44,16,36,23,32,25,34,20,25,29,24,36,21,38)
    P(mid,15,21,19,13,26,7,35,5,43,8,48,11,51,20,45,14,40,18,43,12,34,22,37,16,27,23,22,32,19,22)
    P(high,18,16,22,10,31,6,37,6,43,9,35,8,27,13,31,9,24,15)
    P(high,22,23,28,19,26,23,24,24,22,28)
    P(high,35,19,41,11,39,17)
    L(shine,26,9,31,7);R(shine,32,6,4,1);L(shine,23,23,25,21)
  }else{
    P(ink,16,39,12,33,10,22,6,18,11,18,8,12,16,13,14,7,25,9,30,3,33,6,43,1,42,6,51,5,49,10,56,10,51,16,53,18,47,23,47,19,40,24,41,20,31,24,33,21,27,27,25,34,25,42,21,38)
    P(mid,14,32,12,22,10,20,14,20,11,14,19,16,17,10,25,11,30,5,32,9,40,4,39,8,48,7,45,12,52,12,46,16,47,17,39,20,41,15,29,20,31,18,22,28,22,33)
    P(high,16,17,13,14,21,17,18,11,26,14,30,7,31,11,38,6,34,13,42,11,36,15,43,14,31,18,25,21)
    L(shine,19,12,24,14);L(shine,26,13,30,9);L(shine,33,13,39,9);L(high,45,13,50,12)
  }
  // Raised flight goggles, blue glass
  P(ink,13,21,20,16,27,13,39,12,41,14,43,11,50,10,53,13,53,18,50,20,44,20,41,17,38,21,26,23,23,21,17,26,14,25)
  L(steel,14,22,23,17);L(light,16,20,22,17)
  P(light,24,16,29,14,39,13,40,15,37,20,27,22,25,20)
  P('254174',26,17,29,15,38,14,38,16,36,19,28,20)
  P('298cc0',27,17,37,15,35,18,28,20)
  P('4ce6e9',29,16,34,15,30,19,28,19)
  L(white,33,15,30,18);L('89f9ff',36,16,34,18)
  P(light,43,13,50,11,52,14,51,18,46,19,43,17)
  P('296396',45,14,49,12,51,16,49,17,45,17)
  L('76f2fb',46,16,49,13);dot(48,13,white)
  // Aviation headset and microphone
  P(ink,11,27,15,23,21,22,26,26,26,35,23,39,16,39,11,34)
  P(steel,13,27,17,24,21,24,24,27,24,34,21,37,16,37,13,34)
  R(light,15,26,2,8);R(white,15,27,1,4);R(light,17,24,4,2)
  P(navy,16,29,19,26,22,27,23,30,22,35,17,35)
  R(accent,18,29,4,4);R(edge,18,29,2,2)
  L(ink,21,34,29,42);L(ink,22,34,30,42);R(ink,29,41,8,2);L(light,22,34,29,41)
  R(ink,34,39,5,4);R(steel,35,40,3,2);dot(36,40,light)
}
for(const f of [false,true]){
  const png=new PNG({width,height})
  data=png.data;mirror=f;sky(f);paint(f)
  writeFileSync(new URL('../../game/ui/'+(f?'lark':'gale')+'.png',import.meta.url),PNG.sync.write(png))
}
