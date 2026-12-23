const fs=require('node:fs'), vm=require('node:vm'), assert=require('node:assert/strict')
const code=fs.readFileSync(__dirname+'/../web17/deck.js','utf8')
const framing=vm.runInNewContext(code+'\ncameraFraming')
for (const [width, short, touch, wanted] of [
  [390,390,true,0],[693,390,true,0],[844,390,true,0],[480,450,false,0],
  [600,500,false,.5],[720,540,false,1],[1280,720,false,1],[1024,768,true,1],
  [700,480,true,0],[390,390,false,0]
]) assert.equal(framing(width,short,touch),wanted)
for (let x=1;x<2000;x++) {
  const step=framing(x,560,false)-framing(x-1,560,false)
  assert(step>=0 && step<=.00626)
}
console.log("PASS desktop, embedded, phone landscape & portrait, tablet, monotone resize")
