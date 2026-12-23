const assert = require('node:assert/strict')
const fs = require('node:fs')
const vm = require('node:vm')
const host = vm.runInNewContext(fs.readFileSync(__dirname + '/host.js','utf8') + '\ncreateSkyHost',{TextEncoder,setTimeout,clearTimeout})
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
  const scores = []
  sdk.engagement={sendScore:async score=>scores.push(score.value)}
  let refused = 0
  sdk.game.loadData=async ()=>''
  sdk.game.saveData=async ()=>{if(!refused++)throw Error('retry')}
  const recovery=host(sdk,()=>events.push('interactive'))
  await recovery.prepare()
  actions.pause()
  recovery.connectGame(event=>events.push(event))
  recovery.ready()
  assert.equal(events.at(-1),'pause')
  actions.resume()
  recovery.ready()
  assert.deepEqual(events.slice(-3),['resume','interactive','ready'])
  assert.equal(recovery.writeSave('中文'.repeat(524288)),false)
  assert.equal(recovery.writeSave('snapshot',3),true)
  await new Promise(done=>setImmediate(done))
  assert.equal(events.at(-1),'failed')
  assert.equal(scores.length,0)
  recovery.writeSave('snapshot',3)
  await new Promise(done=>setImmediate(done))
  assert.equal(events.at(-1),'saved')
  assert.equal(refused,2)
  assert.deepEqual(scores,[3])
  recovery.writeSave('same best',3)
  await new Promise(done=>setImmediate(done))
  assert.deepEqual(scores,[3])
  recovery.writeSave('new best',6)
  await new Promise(done=>setImmediate(done))
  assert.deepEqual(scores,[3,6])
  recovery.blockSave()
  assert.equal(recovery.writeSave('bad'),false)
  assert.throws(()=>host(undefined,()=>{}))
  console.log('PASS SDK stub: launch, language, mute, pause while loading, save order, retry, confirmed high scores, size cap, fail closed')
}
verify().catch(error=>{ console.error(error); process.exitCode=1 })
