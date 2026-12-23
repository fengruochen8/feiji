// The public web build runs without any YouTube code or account.
function createSkyHost(sdk, dismiss) {
  let signal = null, paused = false, data = '', pending = null, saving = false
  const host = {
    playable: Boolean(sdk && sdk.IN_PLAYABLES_ENV),
    english: true, sound: true, canSave: false,
    async prepare() {
      if (!this.playable) return
      sdk.game.firstFrameReady()
      this.sound = sdk.system.isAudioEnabled()
      sdk.system.onAudioEnabledChange(on => {
        this.sound = Boolean(on)
        signal?.('sound')
      })
      sdk.system.onPause(() => {
        paused = true
        signal?.('pause')
      })
      sdk.system.onResume(() => {
        paused = false
        signal?.('resume')
        flush()
      })
      await Promise.all([
        sdk.system.getLanguage().then(tag => {
          this.english = !/^zh(-|$)/i.test(tag)
        }).catch(() => {}),
        sdk.game.loadData().then(value => {
          if (value == null || typeof value === 'string') {
            data = value || ''
            this.canSave = true
          }
        }).catch(() => { this.canSave = false })
      ])
    },
    readSave() { return data },
    blockSave() { this.canSave = false },
    writeSave(value) {
      if (!this.canSave) return false
      data = pending = value
      flush()
      return true
    },
    connectGame(callback) {
      signal = callback
      if (this.playable) signal(paused ? 'pause' : 'sound')
    },
    ready() {
      dismiss()
      if (this.playable) sdk.game.gameReady()
    }
  }
  // Only one request at a time. If a player changes several options while
  // saving, write the latest complete snapshot once the first one settles.
  async function flush() {
    if (paused || saving || pending === null || !host.canSave) return
    const value = pending
    pending = null
    saving = true
    try {
      await sdk.game.saveData(value)
      if (pending === null) signal?.('saved')
    } catch {
      if (pending === null) signal?.('failed')
    } finally {
      saving = false
      if (pending !== null) flush()
    }
  }
  return host
}
