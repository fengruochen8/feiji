// Sky Assault 1.7. Only the official YouTube SDK owns persistence and lifecycle.
function createSkyHost(sdk, dismiss) {
  if (!sdk || !sdk.game || !sdk.system) throw Error('YouTube Playables SDK unavailable')
  let signal, running, wake, data = '', pending = null, saving = false
  let previous = 0, confirmedBest = 0, sentBest = 0, sending = false
  let readyRequested = false, readySent = false, result = null
  const size = value => new TextEncoder().encode(value).length
  const valid = value => typeof value === 'string' && size(value) < 3 * 1024 * 1024
  const host = {
    playable:true, english:true, sound:false, paused:false, canSave:false,
    portrait:false, deck:null,
    bindAudio(context) {
      let restore = false
      this.audio = paused => {
        if (paused) {
          restore = context.state === 'running'
          if (restore) context.suspend().catch(() => {})
        } else if (restore) context.resume().catch(() => {})
      }
      if (this.paused) this.audio(true)
    },
    async prepare() {
      sdk.game.firstFrameReady()
      this.sound = !!sdk.system.isAudioEnabled()
      sdk.system.onAudioEnabledChange(value => {
        this.sound = !!value
        if (!this.paused) signal?.('sound')
      })
      sdk.system.onPause(() => {
        if (this.paused) return
        this.paused = true
        running = new Promise(resolve => { wake = resolve })
        this.deck?.freeze(true)
        signal?.('pause')
        this.audio?.(true)
      })
      sdk.system.onResume(() => {
        if (!this.paused) return
        this.paused = false
        wake()
        this.audio?.(false)
        signal?.('resume')
        this.deck?.freeze(false)
        announce()
        report()
        postBest()
        flush()
      })
      // A slow or failed read must never become permission to overwrite a cloud slot.
      await Promise.all([
        limited(() => sdk.system.getLanguage(), 4000).then(tag => {
          this.english = !/^zh(-|$)/i.test(tag)
        }).catch(() => {}),
        limited(() => sdk.game.loadData(), 12000).then(slot => {
          if (valid(slot)) { data = slot; this.canSave = true }
        }).catch(() => {})
      ])
      await this.whenRunning()
    },
    async whenRunning() { while (this.paused) await running },
    frame(fn) {
      // Use the display clock normally. Some embedded WebViews leave very long
      // gaps between paint callbacks. Keep the simulation on a bounded step
      // during play. Cancel the losing callback and honour SDK suspension.
      let fired = false, timer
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
      if (readySent) timer = setTimeout(tick, Math.max(6, 34 - (performance.now()-previous)))
    },
    readSave() { return data },
    blockSave() { this.canSave = false; pending = null },
    writeSave(value, best = 0) {
      if (!this.canSave || !valid(value)) return false
      if (value === data && result !== 'failed') { postBest(); return true }
      data = value
      pending = {value, best}
      result = null
      flush()
      return true
    },
    connectGame(callback) {
      signal = callback
      signal(this.paused ? 'pause' : 'sound')
    },
    send(...args) { if (!this.paused && readySent) signal?.(...args) },
    update(view) { if (!this.paused) this.deck?.render(JSON.parse(view)) },
    ready() { readyRequested = true; announce() }
  }
  function limited(start, ms) {
    let timeout
    return Promise.race([Promise.resolve().then(start),new Promise((_,fail) => {
      timeout = setTimeout(() => fail(Error('SDK timeout')),ms)
    })]).finally(() => clearTimeout(timeout))
  }
  function announce() {
    if (host.paused || !readyRequested || readySent) return
    readySent = true
    dismiss()
    sdk.game.gameReady()
  }
  function report() {
    if (!host.paused && result && pending === null) {
      signal?.(result)
      if (result === 'saved') result = null
    }
  }
  // Only the highest kill count in ONE sortie, after that save was acknowledged.
  // Never post a fabricated seed or a score from a failed write.
  async function postBest() {
    if (host.paused || sending || confirmedBest <= sentBest || !sdk.engagement?.sendScore) return
    const value = confirmedBest
    sending = true
    try {
      await sdk.engagement.sendScore({value})
      sentBest = value
    } catch { /* retry on the next save or resume, never block progress */ }
    finally {
      sending = false
      if (confirmedBest > value) postBest()
    }
  }
  async function flush() {
    if (host.paused || saving || pending === null || !host.canSave) return
    const snapshot = pending
    pending = null
    saving = true
    try {
      await sdk.game.saveData(snapshot.value)
      if (Number.isSafeInteger(snapshot.best)) confirmedBest = Math.max(confirmedBest, snapshot.best)
      postBest()
      result = 'saved'
    } catch { result = 'failed' }
    finally {
      saving = false
      if (pending !== null) flush()
      else report()
    }
  }
  return host
}
