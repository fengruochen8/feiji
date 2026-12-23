const assert=require('node:assert/strict')
const fs=require('node:fs')
const vm=require('node:vm')
const zlib=require('node:zlib')
const qa=__dirname+'/../../artifacts/v172/qa/'
const read=name=>fs.readFileSync(qa+'unpack/'+name)
const config=JSON.parse(read('index.html').toString().match(/const config = (\{.*\})/)[1])
assert.deepEqual(config.persistentPaths,[])
for (const js of ['host.js','index.js','assets.js','deck.js']) {
  new vm.Script(read(js).toString())
}
const verify=async()=>{
  for(const decoded of [false,true]){
    const context={
      fetch:async name=>new Response(decoded?zlib.gunzipSync(read(name)):read(name)),
      SkyHost:{whenRunning:async()=>{}},config,Response,ReadableStream,DecompressionStream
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
    console.log('PASS exact WASM & PCK byte match, HTTP decoding:',decoded)
  }
}
verify().catch(e=>{ console.error(e);process.exitCode=1 })
