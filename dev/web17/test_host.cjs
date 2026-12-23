const assert = require('node:assert/strict')
const fs = require('node:fs')
const vm = require('node:vm')
const host = vm.runInNewContext(fs.readFileSync(__dirname + '/host.js','utf8') + '\ncreateSkyHost',{TextEncoder,setTimeout,clearTimeout})
const turn = () => new Promise(done => setImmediate(done))
async function verify() {
  const events = [], actions = {}, writes = [], resolvers = []
  let load = 'old'
  const sdk = {
    system: {
      getLanguage: async () => 'zh-Hans', isAudioEnabled: () => false,
      onAudioEnabledChange(cb) { actions.volume = cb }, onPause(cb) { actions.pause = cb }, onResume(cb) { actions.resume = cb }
    },
    game: {
      firstFrameReady() { events.push('loading') }, gameReady() { events.push('ready') },
      loadData: async () => load,
      saveData(value) {
        writes.push(value)
        return new Promise((resolve,reject) => resolvers.push({resolve,reject}))
      }
    }
  }
  const instance = host(sdk,() => events.push('visible'))
  assert.equal(instance.writeSave('too early'),false)
  await instance.prepare()
  assert.equal(instance.readSave(),'old')
  assert.equal(instance.english,false)
  assert.equal(instance.sound,false)
  actions.volume(true)
  assert.equal(instance.sound,true)
  assert.equal(instance.writeSave('中文'.repeat(524288)),false)
  assert.equal(instance.writeSave('\uD800'),false)
  instance.connectGame(value => events.push(value))
  instance.ready()
  assert.deepEqual(events,['loading','sound','visible','ready'])

  actions.pause()
  instance.writeSave('A')
  assert.equal(writes.length,0)
  actions.resume()
  instance.writeSave('B')
  instance.writeSave('C')
  assert.deepEqual(writes,['A'])
  resolvers.shift().resolve()
  await turn()
  assert.deepEqual(writes,['A','C'])
  resolvers.shift().resolve()
  await turn()
  assert.equal(instance.saveState,'saved')
  assert.equal(events.at(-1),'saved')

  // A failed latest write remains retryable. The manual retry does not wait for
  // the bounded automatic timer and preserves the exact latest snapshot.
  instance.writeSave('D')
  resolvers.shift().reject(Error('offline'))
  await turn()
  assert.equal(instance.saveState,'failed')
  assert.equal(events.at(-1),'failed')
  assert.equal(instance.retrySave(),true)
  assert.equal(instance.saveState,'saving')
  assert.deepEqual(writes,['A','C','D','D'])
  resolvers.shift().resolve()
  await turn()
  assert.equal(instance.saveState,'saved')

  // An old failure cannot replace newer in-memory progress.
  instance.writeSave('E')
  instance.writeSave('F')
  resolvers.shift().reject(Error('stale'))
  await turn()
  assert.deepEqual(writes,['A','C','D','D','E','F'])
  resolvers.shift().resolve()
  await turn()
  assert.equal(instance.readSave(),'F')
  assert.equal(instance.saveState,'saved')

  const scores = []
  sdk.engagement = {sendScore:async score => scores.push(score.value)}
  instance.writeSave('score',6)
  resolvers.shift().resolve()
  await turn()
  assert.deepEqual(scores,[6])
  let automaticAttempts = 0
  sdk.game.saveData = async value => {
    writes.push(value)
    automaticAttempts++
    if (automaticAttempts === 1) throw Error('temporary network error')
  }
  instance.writeSave('automatic retry')
  await new Promise(done => setTimeout(done,430))
  assert.equal(automaticAttempts,2)
  assert.equal(instance.saveState,'saved')
  assert.ok(events.includes('retrying'))
  instance.blockSave()
  assert.equal(instance.saveState,'blocked')
  assert.equal(instance.writeSave('bad'),false)
  assert.equal(instance.retrySave(),false)

  // A load rejection stays blocked and cannot overwrite a cloud slot.
  load = Promise.reject(Error('offline'))
  const unavailable = host(sdk,() => {})
  await unavailable.prepare()
  assert.equal(unavailable.canSave,false)
  assert.equal(unavailable.saveState,'blocked')
  assert.equal(unavailable.writeSave('do not overwrite'),false)
  assert.throws(() => host(undefined,()=>{}))
  let reads=0, failures=0
  sdk.game.loadData=async ()=>{ if(++reads===1) throw Error('transient'); return 'restored' }
  const recovery=host(sdk,()=>events.push('interactive'))
  await recovery.prepare()
  assert.equal(recovery.readSave(),'restored')
  assert.equal(reads,2)
  actions.pause()
  recovery.connectGame(event=>events.push(event))
  recovery.ready()
  assert.equal(events.at(-1),'pause')
  actions.resume()
  recovery.ready()
  assert.deepEqual(events.slice(-3),['resume','interactive','ready'])
  sdk.game.saveData=async ()=>{failures++; throw Error('offline')}
  recovery.writeSave('snapshot',9)
  await new Promise(done=>setTimeout(done,1700))
  assert.equal(failures,3)
  assert.equal(recovery.saveState,'failed')
  assert.deepEqual(scores,[6])
  sdk.game.saveData=async ()=>{}
  assert.equal(recovery.retrySave(),true)
  await turn()
  assert.equal(recovery.saveState,'saved')
  await recovery.writeSave('same best',9)
  await turn()
  assert.deepEqual(scores,[6,9])
  await recovery.writeSave('new best',12)
  await turn()
  assert.deepEqual(scores,[6,9,12])
  console.log('PASS SDK stub: ordered saves, bounded retry, retry state, stale failure protection, pause, score acknowledgement, size and cloud-read fail closed')
}
verify().catch(error=>{ console.error(error); process.exitCode=1 })
