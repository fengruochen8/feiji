// A CSS-scaled canvas remains 1280 pixels wide inside Godot. Use its actual
// visible width, so the same bundle works in a sidebar, a phone and fullscreen.
function cameraFraming(width, shortSide, touch) {
  if (touch && shortSide <= 500) return 0
  const t = Math.max(0,Math.min(1,(width-480)/240))
  return t*t*(3-2*t)
}

function createDeck(host,canvas) {
  const main = document.getElementById('main')
  const controls = document.getElementById('controls')
  const title = document.getElementById('mission')
  const sub = document.getElementById('telemetry')
  let layout = '', stick, nub
  const held = new Map()
  const buttons = new Map()
  function clear() {
    held.clear()
    if (nub) nub.style.transform = 'none'
    for (const b of buttons.values()) b.classList.remove('pressed')
    host.send('clear')
  }
  const coarse=window.matchMedia('(pointer: coarse)')
  host.finePointer=window.matchMedia('(pointer: fine)').matches
  host.keyGuide=text=>{ document.getElementById('keys').textContent=text }
  // Only the game canvas owns the secondary mouse button. Losing it must
  // clear firing and steering even when the browser swallows mouseup.
  canvas.addEventListener('contextmenu',e=>e.preventDefault())
  // Keep wheel and middle-click actions within the game, including on Windows.
  canvas.addEventListener('mousedown',e=>{ if (e.button===1) e.preventDefault() })
  canvas.addEventListener('auxclick',e=>{ if (e.button===1) e.preventDefault() })
  canvas.addEventListener('wheel',e=>{ if (!e.ctrlKey) e.preventDefault() },{passive:false})
  function releaseMouse(e) {
    if (e.pointerType==='mouse') host.send('pointer_exit')
  }
  canvas.addEventListener('pointerleave',releaseMouse)
  canvas.addEventListener('pointercancel',releaseMouse)
  window.addEventListener('blur',clear)
  window.addEventListener('resize',clear)
  function size() {
    const narrow = main.clientWidth <= main.clientHeight * 1.09
    if (narrow !== host.portrait) {
      host.portrait = narrow
      main.classList.toggle('narrow',narrow)
      clear()
    }
    const mix=cameraFraming(canvas.getBoundingClientRect().width,
      Math.min(main.clientWidth,main.clientHeight),coarse.matches)
    if (mix!==host.framing) {
      host.framing=mix
      host.send('framing',mix)
    }
  }
  const observer=new ResizeObserver(size)
  observer.observe(main)
  observer.observe(canvas)
  coarse.addEventListener('change',size)
  size()
  function move(e) {
    if (held.get(e.pointerId) !== 'stick') return
    const r = stick.getBoundingClientRect()
    const radius = Math.min(r.width,r.height)*.35
    const x = (e.clientX-r.left-r.width/2)/radius
    const y = (e.clientY-r.top-r.height/2)/radius
    const mag = Math.max(1,Math.hypot(x,y))
    nub.style.transform = 'translate('+x*radius/mag+'px,'+y*radius/mag+'px)'
    host.send('axis',x/mag,y/mag)
  }
  function end(e) {
    const key = held.get(e.pointerId)
    if (!key) return
    held.delete(e.pointerId)
    if (key==='stick') { nub.style.transform='none'; host.send('axis',0,0) }
    else { buttons.get(key)?.classList.remove('pressed'); host.send('up',key) }
  }
  function hold(node,key) {
    node.addEventListener('pointerdown',e=>{
      if (host.paused || e.button!==0 || [...held.values()].includes(key)) return
      e.preventDefault()
      node.setPointerCapture(e.pointerId)
      held.set(e.pointerId,key)
      if (key==='stick') move(e)
      else { node.classList.add('pressed'); host.send('down',key) }
    })
    node.addEventListener('pointermove',move)
    for (const evt of ['pointerup','pointercancel','lostpointercapture']) node.addEventListener(evt,end)
  }
  function render(view) {
    const signature = String(view.flying)+view.keysList.join(',')
    if (layout !== signature) {
      layout = signature
      if (held.size) clear()
      controls.replaceChildren()
      buttons.clear()
      controls.className = view.flying ? 'flight' : 'menu'
      if (view.flying) {
        stick = document.createElement('div')
        stick.className = 'stick'
        stick.setAttribute('aria-label',view.en?'Flight stick':'飞行摇杆')
        nub = document.createElement('span')
        stick.append(nub)
        controls.append(stick)
        hold(stick,'stick')
      }
      for (const key of view.keysList) {
        const b = document.createElement('button')
        b.dataset.action=key
        if (['gun','boost','brake'].includes(key)) hold(b,key)
        else {
          // Secondary touches do not synthesize click on mobile browsers.
          // Fire on contact during flight. Ignore the matching compatibility
          // click, but retain real clicks and keyboard/assistive activation.
          let handledTouch = false
          if (view.flying) b.addEventListener('pointerdown',e=>{
            handledTouch = false
            if (host.paused || b.disabled || e.pointerType!=='touch') return
            if (e.isPrimary && (key==='pause' || key==='cinematic')) return
            handledTouch = true
            e.preventDefault()
            host.send('tap',key)
          })
          b.addEventListener('click',e=>{
            if (host.paused || (handledTouch && e.detail!==0)) return
            host.send('tap',key)
            canvas.focus({preventScroll:true})
          })
        }
        buttons.set(key,b)
        controls.append(b)
      }
    }
    document.getElementById('orders').textContent = view.hint
    title.textContent = view.title
    sub.textContent = view.sub
    view.keysList.forEach((key,i)=>{
      const b=buttons.get(key)
      const locked=view.disabled.includes(key)
      const label=(locked?'× ':'')+view.labels[i]
      if (b.textContent!==label) b.textContent=label
      b.disabled=locked
      if (key==='pause') b.setAttribute('aria-label',view.en?'Pause':'暂停')
      b.classList.toggle('hot',key===view.hot)
      b.classList.toggle('selected',key===view.focus)
      b.classList.toggle('ready',view.tone.split(' ').includes(key))
      if (key==='gun') b.style.setProperty('--heat',view.heat+'%')
    })
  }
  return {render,freeze(value){
    main.inert = value
    main.style.pointerEvents = value?'none':''
    if (value) clear()
    else {
      size()
      host.send('framing',host.framing)
      if (window.top===window.self && !document.getElementById('flight')) canvas.focus({preventScroll:true})
    }
  }}
}
