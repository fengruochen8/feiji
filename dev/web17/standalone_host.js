// Browser-only host: lifecycle-safe, but deliberately not a Playables host.
// A synchronous copy covers the browser's deferred user:// IndexedDB flush.
const localSlot = 'SkyAssault:local:pilot'
function createSkyHost(dismiss) {
  let signal
  let waiting = null
  let wake = null
  let previous = 0
  const host = {
    playable:false,
    readLocal() {
      try { return localStorage.getItem(localSlot) || '' } catch { return '' }
    },
    writeLocal(snapshot) {
      try { localStorage.setItem(localSlot,snapshot); return true } catch { return false }
    },
    canSave:true,
    english:!/^zh(-|$)/i.test(navigator.language || 'en'),
    sound:true,
    paused:false,
    portrait:false,
    deck:null,
    bindAudio(context) {
      let restore = false
      this.audio = paused => {
        if (paused) {
          restore = context.state === 'running'
          if (restore) context.suspend().catch(() => {})
        } else if (restore) {
          context.resume().catch(() => {})
        }
      }
      if (this.paused) this.audio(true)
    },
    async prepare() {
      const pause = () => this.pause()
      const resume = () => { if (!document.hidden) this.resume() }
      window.addEventListener('blur',pause)
      window.addEventListener('focus',resume)
      document.addEventListener('visibilitychange',() => document.hidden ? pause() : resume())
    },
    async whenRunning() { while (this.paused) await waiting },
    pause() {
      if (this.paused) return
      this.paused = true
      waiting = new Promise(resolve => { wake = resolve })
      this.deck?.freeze(true)
      signal?.('pause')
      this.audio?.(true)
    },
    resume() {
      if (!this.paused) return
      this.paused = false
      wake?.()
      this.audio?.(false)
      signal?.('resume')
      this.deck?.freeze(false)
    },
    frame(fn) {
      // rAF is the normal clock. The timer covers embedded or backgrounded
      // WebViews that sporadically starve paint callbacks without a pause event.
      let fired = false
      let timer
      const tick = () => {
        if (fired) return
        fired = true
        clearTimeout(timer)
        cancelAnimationFrame(request)
        if (this.paused) { this.whenRunning().then(() => this.frame(fn)); return }
        previous = performance.now()
        fn(previous)
      }
      const request = requestAnimationFrame(tick)
      timer = setTimeout(tick,Math.max(16,34-(performance.now()-previous)))
    },
    connectGame(callback) {
      signal = callback
      signal(this.paused ? 'pause' : 'sound')
    },
    send(...args) { if (!this.paused) signal?.(...args) },
    update(view) { if (!this.paused) this.deck?.render(JSON.parse(view)) },
    ready() { dismiss() }
  }
  return host
}
