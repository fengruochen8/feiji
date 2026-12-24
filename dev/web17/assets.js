// Standard gzip resources. Permit hosts that already decoded Content-Encoding.
// Keep the Wasm stream incremental and restore the PCK's mesh buffers in place.
async function skyAsset(file) {
  await SkyHost.whenRunning()
  if (file !== 'index.wasm' && file !== 'index.pck') return fetch(file)
  const parts = config.parts?.[file]
  const response = parts ? compressedFlightStream(parts) : await fetch(file + '.gz')
  if (!response.ok) throw Error('Missing flight resource ' + file)
  const reader = response.body.getReader()
  let chunk = await reader.read()
  if (!chunk.value?.length) throw Error('Empty resource ' + file)
  const gz = chunk.value[0] === 0x1f
  let stream = new ReadableStream({
    async pull(controller) {
      await SkyHost.whenRunning()
      if (!chunk) chunk = await reader.read()
      if (chunk.done) { controller.close(); return }
      controller.enqueue(chunk.value)
      chunk = null
    },
    cancel(reason) { return reader.cancel(reason) }
  })
  if (gz) stream = stream.pipeThrough(new DecompressionStream('gzip'))
  if (file === 'index.wasm') {
    return new Response(stream, {headers:{'Content-Type':'application/wasm'}})
  }
  const out = new Uint8Array(config.fileSizes[file])
  let offset = 0
  const input = stream.getReader()
  while (true) {
    const next = await input.read()
    if (next.done) break
    out.set(next.value,offset)
    offset += next.value.length
  }
  if (offset !== out.length) throw Error('Incomplete scenery')
  restoreIslands(out, ...config.islands)
  return new Response(out)
}

// Playables preloads these small binary segments in parallel. Consume only the
// next segment in order so Wasm compilation starts before the last one arrives.
function compressedFlightStream(parts) {
  let index = 0
  return new Response(new ReadableStream({
    async pull(controller) {
      if (index === parts.length) { controller.close(); return }
      await SkyHost.whenRunning()
      const [name, size] = parts[index++]
      const response = await fetch(name)
      if (!response.ok) throw Error('Missing flight segment ' + name)
      const data = new Uint8Array(await response.arrayBuffer())
      if (data.length !== size) throw Error('Incomplete flight segment ' + name)
      controller.enqueue(data)
    }
  }))
}

function restoreIslands(out, pos, end) {
  const data = new DataView(out.buffer, out.byteOffset, out.length)
  let scratch = new Uint8Array(0)
  while (pos < end) {
    const vertices = data.getUint32(pos,true)
    const indices = data.getUint32(pos+4,true)
    pos += 8
    for (const [count,stride] of [[vertices,12],[vertices,16],[indices,4]]) {
      const length = count*stride
      if (pos + length > end) throw Error('Invalid island data')
      if (scratch.length < length) scratch = new Uint8Array(length)
      scratch.set(out.subarray(pos,pos+length))
      let src = 0
      for (let lane = 0; lane < stride; lane++) {
        let byte = 0
        for (let i = pos+lane; i < pos+length; i += stride) {
          byte = (byte+scratch[src++]) & 255
          out[i] = byte
        }
      }
      pos += length
    }
  }
  if (pos !== end) throw Error('Invalid island size')
}
