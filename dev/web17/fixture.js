// Development-only adapter. Saved test data exists only in this tab.
const query = new URLSearchParams(location.search)
const qa = query.has('qa')
const locale = query.get('lang') || 'zh-CN'
let sound=!qa, pause, resume, volume, frames=0, saves=0, peak=0, phase='boot', started=0, first=0
const key='SkyAssault17Demo'
const mark=()=>Math.round(performance.now())
function mount() {
  if(!qa) return
  const panel=document.createElement('div')
  panel.style.cssText='position:fixed;left:0;top:0;font:11px monospace;background:#10182f;color:#eee;z-index:9;padding:1px'
  for (const [name,handler] of [['pause',()=>pause()],['resume',()=>resume()],['sound',()=>volume(sound=!sound)]]) {
    const b=document.createElement('button')
    b.textContent=name
    b.style.cssText='font:12px monospace;padding:2px;box-shadow:none;border:1px solid #528'
    b.onclick=handler
    panel.append(b)
  }
  const status=document.createElement('span')
  panel.append(status)
  document.body.append(panel)
  let start=0, count=0, busy=0, meter='—'
  const originalFrame=SkyHost.frame
  SkyHost.frame=function(fn){
    originalFrame.call(this,t=>{
      const a=performance.now()
      fn(t)
      if(phase!=='ready' && phase!=='active') { start=0;return }
      const now=performance.now()
      if (!start || now-start>9000) { start=now; count=busy=0; return }
      busy+=now-a
      count++
      const dt=now-start
      if(dt>3500){
        meter=(count*1000/dt).toFixed(1)+'fps '+(busy/count).toFixed(1)+'ms'
        console.info('SDK fixture | '+meter+' per frame | '+Math.round(peak/1048576)+' MiB | '+document.documentElement.clientWidth+'x'+document.documentElement.clientHeight)
        count=busy=0;start=now
      }
    })
  }
  const tick=()=>{
    peak=Math.max(peak,performance.memory?.usedJSHeapSize||0)
    status.textContent=' '+phase+' '+first+'/'+started+'ms '+frames+'f '+saves+'s '+(sound?'on':'off')+' '+Math.round(peak/1048576)+'MiB '+meter
  }
  tick();setInterval(tick,250)
}
window.ytgame={
  IN_PLAYABLES_ENV:true,
  game:{
    firstFrameReady() {
      first=mark()
      phase='load'
      mount()
      const original=SkyHost.frame
      SkyHost.frame=function(fn){ original.call(this,t=>{frames++;fn(t)}) }
    },
    gameReady() {
      started=mark()
      phase='ready'
      if (qa) {
        const gl=document.getElementById('canvas').getContext('webgl2')
        const info=gl.getExtension('WEBGL_debug_renderer_info')
        console.info('Test renderer:', info?gl.getParameter(info.UNMASKED_RENDERER_WEBGL):gl.getParameter(gl.RENDERER))
        if(query.has('bench')) benchDraws(gl)
        let start=mark(), frames=0
        function rate() {
          frames++
          if (mark()-start>4000) {
            console.info('Test browser RAF '+(1000*frames/(mark()-start)).toFixed(1)+' fps',phase)
            frames=0
            start=mark()
          }
          requestAnimationFrame(rate)
        }
        requestAnimationFrame(rate)
      }
      console.info('SDK fixture: ready, first frame '+first+'ms, interactive '+started+'ms')
    },
    async loadData(){
      if (query.has('failLoad')) throw Error('offline')
      return sessionStorage.getItem(key)||''
    },
    async saveData(data){
      if (query.has('failSave')) throw Error('offline')
      if (data.includes('language=')) throw Error('language in save')
      sessionStorage.setItem(key,data)
      saves++
      console.info('SDK fixture: saved '+new TextEncoder().encode(data).length+'B')
    }
  },
  engagement:{ sendScore:async score=>console.info('SDK fixture: high score '+score.value) },
  system:{
    getLanguage: async()=>locale,
    isAudioEnabled:()=>sound,
    onAudioEnabledChange:cb=>volume=cb,
    onPause:cb=>pause=()=>{phase='paused';cb()},
    onResume:cb=>resume=()=>{phase='active';cb()}
  }
}
// Local diagnostic only. Compare the hardware cost of large geometry draws,
// small draws, and compositor-only frames. Restore the original methods after.
function benchDraws(gl) {
  const names=['drawArrays','drawElements','drawArraysInstanced','drawElementsInstanced']
  const original=names.map(name=>gl[name])
  const modes=['base','no-terrain','no-mesh','no-draw','base']
  let mode=0, draws=0,total=0,n=0,start=mark()
  names.forEach((name,i)=>gl[name]=function(...args) {
    const count=args[i%2?1:2]
    total+=count;draws++
    if (mode===3 || (mode===1 && count>100000) || (mode===2 && count>200))return
    return original[i].apply(gl,args)
  })
  function sample(){
    const elapsed=mark()-start
    n++
    if(elapsed>=4500){
      console.info('BENCH '+modes[mode]+' '+(1000*n/elapsed).toFixed(1)+'fps, '+Math.round(draws/n)+' draws, '+Math.round(total/n)+' indices')
      mode++
      start=mark()
      draws=n=total=0
      if(mode===modes.length){
        names.forEach((name,i)=>gl[name]=original[i])
        return
      }
    }
    requestAnimationFrame(sample)
  }
  requestAnimationFrame(sample)
}
