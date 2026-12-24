const assert=require('node:assert/strict')
const fs=require('node:fs')
const vm=require('node:vm')
const zlib=require('node:zlib')
const qa=__dirname+'/../../artifacts/v191/qa/'
const read=name=>fs.readFileSync(qa+'unpack/'+name)
const config=JSON.parse(read('index.html').toString().match(/const config = (\{.*\})/)[1])
assert.deepEqual(config.persistentPaths,[])
for (const js of ['host.js','index.js','assets.js','deck.js']) {
  new vm.Script(read(js).toString())
}
const verify=async()=>{
  // Validate Playables chunks, plus the standalone .gz transport in both HTTP modes.
  for (const decoded of [null,false,true]){
    const combined=file=>Buffer.concat(config.parts[file.slice(0,-3)].map(([part])=>read(part)))
    const context={
      fetch:async name=>new Response(decoded===null?read(name):decoded?zlib.gunzipSync(combined(name)):combined(name)),
      SkyHost:{whenRunning:async()=>{}},config:decoded===null?config:{...config,parts:null},Response,ReadableStream,DecompressionStream
    }
    const load=vm.runInNewContext(read('assets.js').toString()+'\nskyAsset',context)
    for (const file of ['index.pck','index.wasm']) {
      const raw=fs.readFileSync(qa+'web/'+file)
      const response=await load(file)
      const output=Buffer.from(await response.arrayBuffer())
      assert(output.equals(raw),file+' changed')
      if(file.endsWith('wasm')){
        assert.equal(response.headers.get('content-type'),'application/wasm')
        assert(WebAssembly.validate(output))
      }
    }
    if(decoded===null){
      context.fetch=async()=>new Response(new Uint8Array(5))
      await assert.rejects(load('index.pck'),/Incomplete flight segment/)
      context.fetch=async()=>new Response(null,{status:404})
      await assert.rejects(load('index.wasm'),/Missing flight segment/)
    }
    console.log('PASS WASM & PCK byte match',decoded===null?'segmented':('HTTP decoding '+decoded))
  }
}
verify().catch(e=>{ console.error(e);process.exitCode=1 })
