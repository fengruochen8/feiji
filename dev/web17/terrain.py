"""Lossless channel and byte-plane transform for the baked island vertex buffers.
The PCK header/directory and every non-island byte stay intact. See assets.js.
"""
import struct

def planes(pck, island):
    start = pck.index(island)
    buf = bytearray(pck)
    i = start
    while i < start + len(island):
        n, m = struct.unpack_from('<II', pck, i)
        i += 8
        for count, width in ((n,12),(n,16),(m,4)):
            end = i + count * width
            block = pck[i:end]
            # Delta per byte, never across channels or geometry batches.
            for lane in range(width):
                row = block[lane::width]
                off = i + count * lane
                buf[off:off+count] = bytes((a-b)&255 for a,b in zip(row,b'\0'+row))
            i = end
    assert i == start + len(island)
    return buf, [start,i]
