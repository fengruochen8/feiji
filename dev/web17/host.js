// Sky Assault Playables bridge. YouTube is the only persistent store.
function createSkyHost(sdk, dismiss) {
  if (!sdk || !sdk.game || !sdk.system) throw Error('YouTube Playables SDK unavailable')
  let signal, running, wake, data = '', pending = null, failed = null, saving = false
  let retryTimer = 0, retryCount = 0, sequence = 0
  let previous = 0, confirmedBest = 0, sentBest = 0, sending = false
  let readyRequested = false, readySent = false
  const AUTO_RETRIES = 2
  const RETRY_DELAYS = [350, 1100]
  const size = value => new TextEncoder().encode(value).length
  const wellFormed = value => !String.prototype.isWellFormed || value.isWellFormed()
  const valid = value => typeof value === 'string' && wellFormed(value) && size(value) < 3 * 1024 * 1024
  const clearRetry = () => { if (retryTimer) clearTimeout(retryTimer); retryTimer = 0 }
  const publish = state => {
    host.saveState = state
    if (!host.paused && signal && ['saving','retrying','saved','failed'].includes(state)) signal(state)
  }
  const host = {
    playable:true, english:true, sound:false, paused:false, canSave:false,
    saveState:'ready', portrait:false, deck:null,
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
        if (this.saveState !== 'ready') publish(this.saveState)
        if (failed) scheduleRetry()
        postBest()
        flush()
      })
      // Read before granting any write. A failed or malformed cloud slot stays
      // blocked so a transient outage can never erase a player's progress.
      await Promise.all([
        limited(() => sdk.system.getLanguage(), 4000).then(tag => {
          this.english = !/^zh(-|$)/i.test(tag)
        }).catch(() => {}),
        limited(readCloud, 12000).then(slot => {
          if (!valid(slot)) throw Error('invalid cloud save')
          data = slot
          this.canSave = true
        }).catch(() => { this.canSave = false; publish('blocked') })
      ])
      await this.whenRunning()
    },
    async whenRunning() { while (this.paused) await running },
    frame(fn) {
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
    blockSave() {
      this.canSave = false
      pending = failed = null
      clearRetry()
      publish('blocked')
    },
    writeSave(value, best = 0) {
      if (!this.canSave || !valid(value)) return false
      if (value === data && !failed && !pending) { postBest(); return true }
      data = value
      failed = null
      clearRetry()
      retryCount = 0
      pending = {value, best, sequence:++sequence}
      flush()
      return true
    },
    retrySave() {
      if (!this.canSave || !failed) return false
      clearRetry()
      retryCount = 0
      pending = failed
      failed = null
      publish('retrying')
      flush()
      return true
    },
    connectGame(callback) {
      signal = callback
      signal(this.paused ? 'pause' : 'sound')
      if (this.saveState === 'blocked') signal('failed')
    },
    send(...args) { if (!this.paused && readySent) signal?.(...args) },
    update(view) { if (!this.paused) this.deck?.render(JSON.parse(view)) },
    ready() { readyRequested = true; announce() }
  }
  async function readCloud() {
    for (let i=0; ; i++) {
      await host.whenRunning()
      try { return await sdk.game.loadData() }
      catch (e) {
        if (i >= AUTO_RETRIES || host.saveState === 'blocked') throw e
        await new Promise(resolve => setTimeout(resolve, RETRY_DELAYS[i]))
        if (host.saveState === 'blocked') throw e
      }
    }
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
  function scheduleRetry() {
    if (retryTimer || retryCount >= AUTO_RETRIES || !failed || host.paused) return
    const delay = RETRY_DELAYS[retryCount++]
    retryTimer = setTimeout(() => {
      retryTimer = 0
      if (!failed || host.paused || saving || pending) return
      pending = failed
      failed = null
      publish('retrying')
      flush()
    }, delay)
  }
  // Only acknowledged saves may produce a public score. The write sequence
  // keeps a late response from announcing stale data as the latest cloud save.
  async function postBest() {
    if (host.paused || sending || confirmedBest <= sentBest || !sdk.engagement?.sendScore) return
    const value = confirmedBest
    sending = true
    try {
      await sdk.engagement.sendScore({value})
      sentBest = value
    } catch { /* retry after the next confirmed save or resume */ }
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
    publish('saving')
    try {
      await sdk.game.saveData(snapshot.value)
      if (Number.isSafeInteger(snapshot.best)) confirmedBest = Math.max(confirmedBest, snapshot.best)
      postBest()
      if (pending === null && failed === null && snapshot.sequence === sequence) publish('saved')
    } catch {
      // A newer request wins. Do not replace it with a failure from an older save.
      if (pending === null && snapshot.sequence === sequence) {
        failed = snapshot
        publish('failed')
        scheduleRetry()
      }
    } finally {
      saving = false
      if (pending !== null) flush()
    }
  }
  return host
}
