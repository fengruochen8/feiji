// Run with Node and Playwright. Chrome interacts with the exported game through
// the same inputs as a player. A private loopback fixture supplies a blank save.
const {chromium}=require('playwright'), assert=require('node:assert/strict')
const {spawn}=require("node:child_process"), fs=require("fs"), path=require("path"), {once}=require("events")
const hash=require('node:crypto').createHash('sha256').update(fs.readFileSync(path.join(__dirname,'../../release/Playables-v1.9.1/SkyAssault-v1.9.1-Playables.zip'))).digest('hex')
const mode=process.argv[2]||"mouse",portrait=mode.startsWith('portrait'),mouse=mode.startsWith("mouse"),touch=!mouse,probe=mode.endsWith('probe')
const boss=mode.endsWith('boss')
const dim=portrait?[390,844]:mouse?[1280,720]:[844,390]
const snooze=ms=>new Promise(r=>setTimeout(r,ms))
const modes=['mouse','touch','portrait','mouseprobe','touchprobe','portraitprobe','mousekeys','mouseboss','touchboss','portraitboss']
assert(modes.includes(mode),'Expected '+modes.join(' | '))
const out=path.resolve(__dirname,'../../artifacts/v191/output/playwright')
fs.mkdirSync(out,{recursive:true})
const port=19390+modes.indexOf(mode)
const preview=spawn("python",[path.join(__dirname,'preview.py'),'--port',String(port)],{windowsHide:true,stdio:['ignore','pipe','pipe']})
preview.stderr.on('data',b=>{if(!b.toString().includes(' 200 '))console.error('server',b.toString())})
let browser,page,cdp,rect,shots=[],done="",hostReady=0,killCount=0,lockId=0,total=-1,logdata=[],next=false,stats
const name=path.join(out,mode+"-"),log=(...s)=>{logdata.push(s.join(" "));console.log(mode,...s)}
const snap=async n=>{await page.screenshot({path:name+n+'.png',timeout:5000});shots.push(n)}
async function main(){
 await Promise.race([once(preview.stdout,'data'),once(preview,'exit').then(()=>{throw Error('preview failed')})])
 browser=await chromium.launch({channel:'chrome',headless:true,args:['--enable-gpu']})
 const ctx=await browser.newContext({viewport:{width:dim[0],height:dim[1]},isMobile:touch,hasTouch:touch,deviceScaleFactor:1,locale:'zh-CN'})
 page=await ctx.newPage()
 cdp=await ctx.newCDPSession(page)
 page.on('pageerror',e=>log("PAGE ERROR",e))
 page.on('console',m=>{
  const s=m.text().trim()
  if(/Sortie \||Debrief \||SDK fixture: ready|ERROR|Campaign \|/.test(s)) log(s)
  if(s.includes('Debrief |'))done=s
  if(s.includes('SDK fixture: ready'))hostReady=+s.match(/interactive (\d+)/)[1]
  if(s.includes('Scramble | stage 2'))next=true
  let r
  if(r=s.match(/lock #(\d+) at/)) lockId=+r[1]
  if(r=s.match(/kill #\d+ \| (\d+)\/(\d+)/)){killCount=+r[1];total=+r[2];lockId=0}
 })
 await page.addInitScript(()=>{
  const rec=window._inputAudit={keys:0,mouseDown:0,mouseMove:0,touchDown:0,touchMove:0,peakFingers:0,untrusted:0,presses:[]}
  for(const t of ['keydown','keyup','pointerdown','pointermove','touchstart'])addEventListener(t,e=>{
   if(!e.isTrusted) rec.untrusted++
   if(e.type.startsWith('key'))rec.keys++
   else if(e.type==='touchstart')rec.peakFingers=Math.max(rec.peakFingers,e.touches.length)
   else{
    rec[e.pointerType+(e.type==='pointerdown'?'Down':'Move')]++
    if(e.type==='pointerdown')rec.presses.push([Math.round(performance.now()),e.pointerType,e.button,Math.round(e.clientX),Math.round(e.clientY)])
   }
  },{capture:true,passive:true})
 })
 // Only the final mission fixture starts from a prior campaign profile.
 if(boss)await page.addInitScript(()=>sessionStorage.setItem('SkyAssault17Demo',
  '[pilot]\n\ndifficulty=2\n\n[chapters]\nstars0=3\nstars1=3\nstars2=3\nstars3=3\nstars4=3\n'))
 await page.goto('http://127.0.0.1:'+port+'/')
 await page.waitForSelector('#flight',{state:'detached',timeout:22000});await snooze(950)
 rect=await page.locator("canvas").boundingBox()
 const startup=await page.evaluate(ready=>{
  const results=[...performance.getEntriesByType('navigation'),...performance.getEntriesByType('resource')].map(x=>[new URL(x.name).pathname,x.encodedBodySize,x.transferSize,x.responseEnd]).filter(x=>x[3]<=ready+1)
  return {results,bytes:results.reduce((s,x)=>s+x[1],0),transfer:results.reduce((s,x)=>s+x[2],0),coarse:matchMedia('(pointer: coarse)').matches}
 },hostReady)
 log('resources',startup.results.length,startup.bytes,startup.transfer,JSON.stringify(rect));await snap('home')
 const xy=(x,y)=>[Math.round(rect.x+x/1280*rect.width),Math.round(rect.y+y/720*rect.height)]
 const act=k=>page.locator('#controls [data-action="'+k+'"]')
 const tap=async(x,y,k,delay=180)=>{if(portrait&&k)await act(k).tap({timeout:2200});else if(mouse)await page.mouse.click(...xy(x,y),{delay:54});else await page.touchscreen.tap(...xy(x,y));await snooze(delay)}
 const parts=await page.evaluate(()=>Object.values(config.parts).flat().map(([name])=>name))
 assert(parts.length>2)
 for(const file of parts){
  assert.equal(startup.results.filter(r=>r[0].endsWith(file)).length,1,'Only one transfer of '+file)
 }
 assert(startup.transfer<15*1024*1024 && startup.transfer>0)
 const profile=()=>page.evaluate(()=>sessionStorage.getItem('SkyAssault17Demo')||'')
 const layout=async()=>assert.deepEqual(await page.evaluate(()=>[...document.querySelectorAll('#controls button, canvas')].filter(el=>{
   const r=el.getBoundingClientRect()
   return r.width>0 && (r.top < -1 || r.bottom>innerHeight+1 || r.left< -1 || r.right>innerWidth+1 || el.scrollHeight>el.clientHeight+3)
 }).map(b=>b.dataset.action||'canvas')),[])
 const fingers=new Map()
 const tEvent=async(type)=>cdp.send('Input.dispatchTouchEvent',{type,touchPoints:[...fingers.values()]})
 const finger=async(id,x,y,absolute=false)=>{let moving=fingers.has(id);let p=absolute?[x,y]:xy(x,y);fingers.set(id,{x:p[0],y:p[1],id,radiusX:3,radiusY:3,force:.7});await tEvent(moving?'touchMove':'touchStart')}
 // With multiple fingers CDP expects the point being lifted. An empty
 // touchEnd clears every active contact, so use it only for the last one.
 const lift=async(id)=>{
  const touchPoints=fingers.size>1?[fingers.get(id)]:[]
  fingers.delete(id)
  await cdp.send('Input.dispatchTouchEvent',{type:'touchEnd',touchPoints})
 }
 const center=async el=>{const box=await el.boundingBox();return [box.x+box.width/2,box.y+box.height/2]}
 const hold=async(k,x,y,id=1)=>{if(portrait)await finger(id,...await center(act(k)),true);else await finger(id,x,y)}
 await tap(1101,61,'options')
 await tap(395,573,'controls')
 await snap('controls')
 await tap(306,238,'controls_bind_move_left')
 await snap('remap')
 await layout()
 await tap(500,224,'controls_key_page2')
 await tap(632,406,'controls_key_81')
 await snap('swapped')
 assert.match(await profile(),/bind_move_left=81/)
 await tap(923,495,'controls_reset')
 assert.match(await profile(),/bind_move_left=65/)
 await tap(306,238,'controls_bind_move_left')
 await tap(210,124,'controls_cancel')
 await tap(210,124,'controls_close')
 await tap(210,124,'close')
 await tap(1090,532,'difficulty')
 await snap('difficulty')
 await tap(466,probe||boss?415:221,probe||boss?'level2':'level0')
 await tap(1095,611,'combat',580)
 await snap('flight')
 await layout()
 if(mode==='mousekeys'){
  await page.evaluate(()=>window.addEventListener('keydown',e=>{if(e.key==='Escape')window.escPrevented=e.defaultPrevented}))
  await page.keyboard.down('d');await page.keyboard.down('e');await snooze(425);await snap('keyboard');await page.keyboard.up('e');await page.keyboard.up('d')
  await page.keyboard.press('Space');await snooze(250);await snap('key-roll')
  await page.keyboard.press('p');await snooze(240);await snap('key-pause')
  await page.keyboard.press('Escape');await snooze(350);await snap('key-resume');assert.equal(await page.evaluate(()=>window.escPrevented),false)
  await page.keyboard.down('j');await snooze(335);await page.keyboard.up('j');assert(logdata.some(s=>s.includes('cannon fire')))
  const audit=await page.evaluate(()=>window._inputAudit)
  assert(audit.keys>0)
  stats={hash,mode,rect,hostReady,startup,audit,shots}
  log('Keyboard fired after pause and resume');return
 }
 await tap(1212,61,'pause',350)
 await snap('pause')
 await tap(791,520,'resume',270)
 if(mode==='portraitprobe'){
  await act('follow').tap()
  await page.locator('[data-action="missile"].ready').waitFor({timeout:7000})
  await page.evaluate(()=>{
   window.touchTrace=[]
   for(const event of ['pointerdown','pointerup','pointercancel']){
    addEventListener(event,e=>window.touchTrace.push([event,e.target.dataset.action,e.pointerId,e.isPrimary]),true)
   }
  })
  await hold('gun',0,0)
  for(const key of ['missile','roll','follow']){
   await hold(key,0,0,2);await snooze(115)
   if(key==='roll')await snap('dual')
   await lift(2);await snooze(95)
  }
  await lift(1);await snooze(250)
  const trace=await page.evaluate(()=>window.touchTrace)
  log('Two finger check',JSON.stringify(trace))
  assert.deepEqual(trace.filter(e=>e[0]==='pointerdown').map(e=>e[1]),['gun','missile','roll','follow'])
  assert.equal(trace.at(-1)[1],'gun')
  assert.equal(logdata.filter(s=>s.includes('missile away')).length,1)
  assert(logdata.some(s=>s.includes('cannon fire')))
  assert.deepEqual(logdata.filter(s=>s.includes('pursuit ')).map(s=>s.split('pursuit ')[1]),['on','off'])
 }
 if(boss){
  // Hold the gun with the first finger and evade/launch with the second.
  await tap(mouse?111:355,mouse?632:616,'follow')
  if(mouse)await page.mouse.move(640,314)
  async function auxiliary(action,x,y,button){
   if(mouse)return page.mouse.click(640,314,{button,delay:45})
   await hold(action,x,y,2);await snooze(70);await lift(2)
  }
  const gunDown=()=>mouse?page.mouse.down():hold('gun',1153,570)
  const gunUp=()=>mouse?page.mouse.up():lift(1)
  let gun=false,start=Date.now(),missile=-3000,evaded=0,burst=0
  let lastContact=0,observed=0
  while(!done && Date.now()-start<105000){
   const now=Date.now()-start
   if(killCount===8){if(gun){await gunUp();gun=false};await snooze(150);continue}
   if(!mouse){
    const events=logdata.filter(l=>/lock #|kill #|in range #|wave [0-9]/.test(l)).length
    if(events!==observed){observed=events;lastContact=now}
    if(now-lastContact>3900){
     await hold('brake',947,442,2);await snooze(395);await lift(2)
     await auxiliary('follow',355,616);await snooze(155)
     if(logdata.filter(s=>s.includes('pursuit ')).at(-1)?.endsWith('off'))await auxiliary('follow',355,616)
     lastContact=now
    }
   }
   const threats=logdata.filter(s=>s.includes("threat launched")).length
   if(threats>evaded){
    evaded=threats;await auxiliary('roll',1065,422,'middle')
   }
   if(lockId && now-missile>2790){
    await auxiliary('missile',990,596,'right');missile=now;lockId=0
   }
   if(!gun && now>=burst){await gunDown();gun=true;burst=now+1020}
   else if(gun && now>=burst){await gunUp();gun=false;burst=now+605}
   if(killCount===7 && logdata.some(x=>x.includes('phase 1')) && !shots.includes('boss1'))await snap('boss1')
   if(logdata.some(x=>x.includes('phase 2')) && !shots.includes('boss2'))await snap('boss2')
   await snooze(65)
  }
  if(gun)await gunUp()
  await snooze(490);await snap('result')
  assert(done.includes('won | stage 6 | kills 8') && shots.includes('boss2'),'Expected both boss phases and win')
 }else if(probe){
  await tap(1127,61,'hud');await snap('hud');await tap(1127,61,'hud')
  await tap(1212,146,'cinematic');await snap('photo');await tap(640,318,'cinematic');await snap('restored')
  if(mouse){
   for(const [key,x,y] of [['boost',81,685],['brake',199,685],['roll',334,685],['follow',74,643]]){
    await page.mouse.move(x,y);await page.mouse.down();await snooze(210);await snap('hit-'+key);await page.mouse.up();await page.mouse.move(640,312);await snooze(120)
   }
   assert(!logdata.some(s=>s.includes('cannon fire')),'HUD activated gun')
   assert(logdata.some(s=>s.includes('pursuit on')),'chase did not start')
   await page.mouse.wheel(0,-120);await snooze(130);await snap('wheel-up')
   await page.mouse.wheel(0,120);await snooze(130);await snap('wheel-down')
   await page.mouse.click(640,312,{button:'middle'});await snooze(240);await snap('middle')
   await tap(305,633);await tap(975,681)
   assert(logdata.some(s=>s.includes('cannon fire')))
  }else if(portrait){
   for(const [w,h] of [[360,1280],[360,840],[360,640],[600,800],[600,600],[800,600],[1280,720],[1050,450],[1280,360],[390,844]]){
    await page.setViewportSize({width:w,height:h});await snooze(385);await layout();log('layout',w,h)
   }
   await act('follow').tap();await snooze(200)
   await act('roll').tap();await snooze(215);await snap('hit-roll')
   assert(logdata.some(s=>s.includes('pursuit on')))
   assert.equal(logdata.filter(s=>s.includes('Scramble | stage 1')).length,1)
  }else{
   await finger(1,164,568);await finger(1,208,544);await finger(2,1153,570);await snooze(335);await snap("dual");await lift(2);await lift(1)
   for(const [key,x,y] of [['boost',1183,402],['brake',947,442],['roll',1065,422]]){await finger(1,x,y);await snooze(320);await snap('hit-'+key);await lift(1);await snooze(170)}
   await tap(355,616);await tap(355,616)
  }
  await tap(109,227,'target')
  await tap(1212,61,'pause');await tap(488,596,'home');await snap('back')
 }else{
  if(mouse){await page.mouse.move(742,296);await snooze(120);await page.mouse.move(640,314)}
  else if(portrait){let [x,y]=await center(page.locator('.stick'));await finger(1,x,y,true);await finger(1,x+12,y-8,true);await snooze(130);await lift(1)}
  else {await finger(1,164,568);await finger(1,181,558);await snooze(150);await lift(1)}
  await tap(109,227,'target')
  await tap(mouse?105:355,mouse?632:616,"follow");await tap(mouse?105:355,mouse?632:616,"follow")
  if(mouse)await page.mouse.move(640,314)
  const start=Date.now()
  let gun=false,lastFire=0,missile=0
  while(!done&&Date.now()-start<125000){
   const ms=Date.now()-start
   if(total>0&&killCount===total){if(gun){if(mouse)await page.mouse.up();else await lift(1);gun=false};await snooze(110);continue}
   if(gun && ms-lastFire>760){
    if(mouse)await page.mouse.up();else await lift(1)
    gun=false
   }
   if(!gun && lockId && ms-missile>3200 && ms>900){
    if(mouse)await page.mouse.click(640,314,{button:"right",delay:55})
    else await tap(990,596,'missile',40)
    missile=ms;lockId=0
   }
   if(!gun&&ms-lastFire>1230){
    if(mouse)await page.mouse.down();else await hold('gun',1153,570)
    gun=true;lastFire=ms
   }
   if(ms>2350&&!shots.includes("battle"))await snap("battle")
   await snooze(60)
  }
  if(gun){if(mouse)await page.mouse.up();else await lift(1)}
  await snooze(740);await snap('result')
  if(done.includes('won')){
   await tap(788,520,'next',680);await snap('next')
   await tap(1212,61,'pause',225);await tap(480,593,'home',450);await snap('back')
  }
 }
 if(!probe && !boss){
  assert(done.includes('won | stage 1 | kills 14')&&next,'Expected first clear and stage 2')
  assert(logdata.some(s=>s.includes('missile away'))&&logdata.some(s=>s.includes('cannon fire')))
 }
 assert(!logdata.some(s=>s.includes('ERROR')))
 assert(logdata.some(s=>s.includes('pursuit on')),'Missing chase')
 if(mode==='touchprobe'||mode==='portraitprobe')assert.equal(await page.evaluate(()=>window._inputAudit.peakFingers),2)
 const audit=await page.evaluate(()=>window._inputAudit)
 stats={hash,mode,done,next,rect,hostReady,startup,audit,shots}
 log("stats",JSON.stringify({...stats,audit:{...audit,presses:audit.presses.length},startup:undefined}))
 if(audit.keys||audit.untrusted||(mouse?audit.touchDown:audit.mouseDown)) throw Error('Unexpected input source')
}
main().catch(async e=>{log('failure',String(e),e.stack);if(page)await snap("failure").catch(()=>{});process.exitCode=1}).finally(async()=>{if(browser)await browser.close();preview.kill();fs.writeFileSync(name+'audit.json',JSON.stringify({stats,logdata},null,2))})
