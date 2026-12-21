// Emscripten 4.0.17 uses whole-file replacement for each page write under JSPI.
// Keep WasmFS in charge of handle lifetimes, SQLite journaling and flush ordering.
if (typeof LibraryManager.library.$wasmfsOPFSCreateAsyncAccessHandle !== 'function') {
  throw new Error('Check the WasmFS OPFS access factory before upgrading Emscripten')
}

addToLibrary({
  $wasmfsOPFSCreateAsyncAccessHandle__deps: ['$FileSystemAsyncAccessHandle'],
  $wasmfsOPFSCreateAsyncAccessHandle: async file => {
    // A lock, quota or I/O error must reach SQLite, never retry with weaker locks.
    if (typeof file.createSyncAccessHandle !== 'function') return new FileSystemAsyncAccessHandle(file)
    const handle = await file.createSyncAccessHandle()

    // Only this exclusive handle can mutate the file. Coalesce consecutive page
    // reads, not random lookups, and never buffer SQLite's writes or flushes.
    let buffer, start = 0, length = 0, next = -1
    function invalidate() {
      length = 0
      next = -1
    }
    return {
      read(target, options) {
        const at = options.at
        const size = target.byteLength
        const offset = at - start
        if (length && offset >= 0 && offset + size <= length) {
          target.set(buffer.subarray(offset, offset + size))
          next = at + size
          return size
        }
        if (at !== next || size < 4096 || size > 65536) {
          const count = handle.read(target, options)
          next = at + count
          return count
        }
        if (!buffer) buffer = new Uint8Array(128 * 1024)
        invalidate()
        length = handle.read(buffer, options)
        start = at
        const count = Math.min(length, size)
        target.set(buffer.subarray(0, count))
        next = at + count
        return count
      },
      write(data, options) {
        invalidate()
        return handle.write(data, options)
      },
      truncate(size) {
        invalidate()
        return handle.truncate(size)
      },
      getSize() { return handle.getSize() },
      flush() { return handle.flush() },
      close() { return handle.close() }
    }
  }
})
