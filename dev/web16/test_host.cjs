const assert = require('node:assert/strict')
const fs = require('node:fs')
const vm = require('node:vm')
const host = vm.runInNewContext(fs.readFileSync(__dirname + '/host.js','utf8') + '\ncreateSkyHost')
async function verify() {
  const events = [], actions = {}, writes = []
  let resolve
  const sdk = {
    IN_PLAYABLES_ENV: true,
    system: {
      getLanguage: async () => 'zh-Hans',
      isAudioEnabled: () => false,
      onAudioEnabledChange(cb) { actions.volume = cb },
      onPause(cb) { actions.pause = cb },
      onResume(cb) { actions.resume = cb }
    },
    game: {
      firstFrameReady() { events.push('loading') },
      gameReady() { events.push('ready') },
      loadData: async () => 'old',
      saveData: value => {
        writes.push(value)
        return new Promise(done => { resolve = done })
      }
    }
  }
  const instance=host(sdk,()=>events.push('visible'))
  assert.equal(instance.writeSave('too early'),false)
  await instance.prepare()
  assert.equal(instance.readSave(),'old')
  assert.equal(instance.english,false)
  assert.equal(instance.sound,false)
  instance.connectGame(value => events.push(value))
  instance.ready()
  assert.deepEqual(events,['loading','sound','visible','ready'])
  actions.volume(true)
  assert.equal(instance.sound,true)
  actions.pause()
  instance.writeSave('A')
  assert.equal(writes.length,0)
  actions.resume()
  instance.writeSave('B')
  instance.writeSave('C')
  assert.deepEqual(writes,['A'])
  resolve()
  await new Promise(done=>setImmediate(done))
  assert.deepEqual(writes,['A','C'])
  resolve()
  await new Promise(done=>setImmediate(done))
  assert.deepEqual(events.slice(-4),['sound','pause','resume','saved'])
  sdk.game.saveData=async ()=>{ throw Error('offline') }
  instance.writeSave('D')
  await new Promise(done=>setImmediate(done))
  assert.equal(events.at(-1),'failed')
  sdk.game.loadData=async ()=>{throw Error('unavailable')}
  const unavailable=host(sdk,()=>{})
  await unavailable.prepare()
  assert.equal(unavailable.writeSave('do not overwrite'),false)
  const web=host(undefined,()=>{})
  await web.prepare()
  assert.equal(web.playable,false)
  console.log('PASS SDK stub: loading, language, mute, lifecycle, save order and recovery, ordinary web')
}
verify().catch(error=>{ console.error(error); process.exitCode=1 })
