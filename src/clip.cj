package zhex

import std.collection.*

/* ==================== 剪贴板历史服务 ==================== */

const CLIP_TEXT_MAX: Int64 = 65536
const CLIP_UNITS_SCAN_MAX: Int64 = 200000
const CLIP_FILES_MAX: Int64 = 50
const CLIP_FMT_UNSET: UInt32 = 0xFFFFFFFF
const CLIP_IMG_MAX: Int64 = 20 * 1024 * 1024

var CLIP_FMT_MONITOR: UInt32 = CLIP_FMT_UNSET
var CLIP_FMT_INCLUDE: UInt32 = CLIP_FMT_UNSET
var CLIP_FMT_IGNORE: UInt32 = CLIP_FMT_UNSET
var CLIP_FMT_PNG: UInt32 = CLIP_FMT_UNSET

class ClipSnap {
  var kind: String = ""
  var content: String = ""
}

/** 稳定去重哈希：h*31 始终 < 3.2e10，不会溢出 64 位 */
func clipHash(kind: String, s: String): String {
  var h: Int64 = 17
  for (b in kind.toArray()) {
    h = (h * 31 + Int64(b)) % 1000000007
  }
  h = (h * 31 + 1) % 1000000007
  for (b in s.toArray()) {
    h = (h * 31 + Int64(b)) % 1000000007
  }
  return h.toString()
}

func clipFormatOf(name: String, cached: UInt32): UInt32 {
  if (cached != CLIP_FMT_UNSET) {
    return cached
  }
  let w = toWide(name)
  let v = unsafe { RegisterClipboardFormatW(w) }
  freeWide(w)
  return v
}

func readByteAt(p: CPointer<UInt8>, i: Int64): UInt32 {
  return UInt32(unsafe { p.read(i) })
}

func readU32At(p: CPointer<UInt8>, off: Int64): UInt32 {
  return readByteAt(p, off) | (readByteAt(p, off + 1) << 8) | (readByteAt(p, off + 2) << 16) | (readByteAt(p, off + 3) << 24)
}

/** 打开剪贴板，失败时重试（其他进程可能正占用） */
func clipOpenRetry(): Bool {
  var i: Int64 = 0
  while (i < 5) {
    if (unsafe { OpenClipboard(CPointer<Unit>()) } != 0) {
      return true
    }
    unsafe { Sleep(30) }
    i++
  }
  return false
}

func readClipText(): String {
  let h = unsafe { GetClipboardData(CF_UNICODETEXT) }
  if (h.isNull()) {
    return ""
  }
  let p = unsafe { GlobalLock(h) }
  if (p.isNull()) {
    return ""
  }
  let wp = CPointer<UInt16>(p)
  let units = wideLenCapped(wp, 0, CLIP_UNITS_SCAN_MAX + 1)
  var out = ""
  if (units > CLIP_UNITS_SCAN_MAX) {
    let tmp = unsafe { LibC.malloc<UInt16>(count: CLIP_UNITS_SCAN_MAX + 1) }
    var i: Int64 = 0
    while (i < CLIP_UNITS_SCAN_MAX) {
      unsafe { tmp.write(i, unsafe { wp.read(i) }) }
      i++
    }
    unsafe { tmp.write(CLIP_UNITS_SCAN_MAX, UInt16(0)) }
    out = fromWideAt(tmp, 0)
    unsafe { LibC.free(tmp) }
  } else {
    out = fromWideAt(wp, 0)
  }
  unsafe { GlobalUnlock(h) }
  if (Int64(out.toRuneArray().size) > CLIP_TEXT_MAX) {
    out = runesSlice(out, 0, CLIP_TEXT_MAX)
  }
  if (out.trimAscii().isEmpty()) {
    return ""
  }
  return out
}

/** 扫描带 NUL 结尾的 UTF-16，最多扫 maxUnits 个码元，防止异常数据导致死循环 */
func wideLenCapped(p: CPointer<UInt16>, start: Int64, maxUnits: Int64): Int64 {
  var i: Int64 = 0
  while (i < maxUnits) {
    if (unsafe { p.read(start + i) } == 0) {
      break
    }
    i++
  }
  return i
}

/** 手工解析 DROPFILES，避免 DragQueryFileW 的句柄类型转换问题 */
func readClipFiles(): String {
  let h = unsafe { GetClipboardData(CF_HDROP) }
  if (h.isNull()) {
    logLine("clip files: null hdrop")
    return ""
  }
  let base = unsafe { GlobalLock(h) }
  if (base.isNull()) {
    logLine("clip files: lock failed")
    return ""
  }
  let bp = CPointer<UInt8>(base)
  let start = Int64(readU32At(bp, 0))
  let wide = readU32At(bp, 16) != 0
  var out = ""
  var count: Int64 = 0
  if (wide && start >= 20 && start < 1048576) {
    let wp = CPointer<UInt16>(base)
    var idx = start / 2
    let maxIdx = start / 2 + 262144
    while (count < CLIP_FILES_MAX && idx < maxIdx) {
      let n = wideLenCapped(wp, idx, 4096)
      if (n <= 0) {
        break
      }
      let s = fromWideAt(wp, idx)
      if (!out.isEmpty()) {
        out += "\n"
      }
      out += s
      count++
      idx += n + 1
    }
  }
  unsafe { GlobalUnlock(h) }
  return out
}

/* ---------- 图片历史 ---------- */

func readU32BE(p: CPointer<UInt8>, off: Int64): UInt32 {
  return (readByteAt(p, off) << 24) | (readByteAt(p, off + 1) << 16) | (readByteAt(p, off + 2) << 8) | readByteAt(p, off + 3)
}

/** 按字节偏移写（putU32 的 idx 是 UInt32 元素下标，不适用于 BMP 文件头） */
func putU32At(p: CPointer<UInt8>, off: Int64, v: UInt32): Unit {
  unsafe {
    p.write(off, UInt8(v & 0xFF))
    p.write(off + 1, UInt8((v >> 8) & 0xFF))
    p.write(off + 2, UInt8((v >> 16) & 0xFF))
    p.write(off + 3, UInt8((v >> 24) & 0xFF))
  }
}

func clipImgDir(): String {
  let d = pathJoin(appDataDir(), "clip")
  ensureDir(d)
  return d
}

/** 采样哈希：大图不逐字节遍历，取长度+等距样本，碰撞概率可忽略 */
func clipHashImg(kind: String, p: CPointer<UInt8>, n: Int64): String {
  var h: Int64 = 17
  for (b in kind.toArray()) {
    h = (h * 31 + Int64(b)) % 1000000007
  }
  let step = if (n > 65536) { n / 4096 } else { 1 }
  var i: Int64 = 0
  while (i < n) {
    h = (h * 31 + Int64(unsafe { p.read(i) })) % 1000000007
    i += step
  }
  h = (h * 31 + (n % 1000000007)) % 1000000007
  return h.toString()
}

func writeFileBytes(path: String, data: CPointer<UInt8>, n: Int64): Bool {
  if (n <= 0) {
    return false
  }
  let w = toWide(path)
  let h = unsafe { CreateFileW(w, 0x40000000, 0, CPointer<Unit>(), 2, 0x80, CPointer<Unit>()) }
  freeWide(w)
  if (h.isNull()) {
    return false
  }
  var written: UInt32 = 0
  let ok = unsafe { WriteFile(h, data, UInt32(n), inout written, CPointer<Unit>()) } != 0
  unsafe { CloseHandle(h) }
  return ok && Int64(written) == n
}

func readFileBytes(path: String): (CPointer<UInt8>, Int64) {
  let w = toWide(path)
  let h = unsafe { CreateFileW(w, 0x80000000, 1, CPointer<Unit>(), 3, 0x80, CPointer<Unit>()) }
  freeWide(w)
  if (h.isNull()) {
    return (CPointer<UInt8>(), 0)
  }
  var high: UInt32 = 0
  let size = Int64(unsafe { GetFileSize(h, inout high) })
  if (size <= 0 || size > CLIP_IMG_MAX * 2) {
    unsafe { CloseHandle(h) }
    return (CPointer<UInt8>(), 0)
  }
  let buf = unsafe { LibC.malloc<UInt8>(count: size) }
  var got: UInt32 = 0
  let ok = unsafe { ReadFile(h, buf, UInt32(size), inout got, CPointer<Unit>()) } != 0
  unsafe { CloseHandle(h) }
  if (!ok || Int64(got) != size) {
    unsafe { LibC.free(buf) }
    return (CPointer<UInt8>(), 0)
  }
  return (buf, size)
}

/** 读取剪贴板指定格式到独立缓冲区（剪贴板需已打开） */
func readClipFormatBytes(fmt: UInt32): (CPointer<UInt8>, Int64) {
  let h = unsafe { GetClipboardData(fmt) }
  if (h.isNull()) {
    return (CPointer<UInt8>(), 0)
  }
  let n = Int64(unsafe { GlobalSize(h) })
  if (n <= 0 || n > CLIP_IMG_MAX) {
    return (CPointer<UInt8>(), 0)
  }
  let p = unsafe { GlobalLock(h) }
  if (p.isNull()) {
    return (CPointer<UInt8>(), 0)
  }
  let sp = CPointer<UInt8>(p)
  let buf = unsafe { LibC.malloc<UInt8>(count: n) }
  var i: Int64 = 0
  while (i < n) {
    unsafe { buf.write(i, unsafe { sp.read(i) }) }
    i++
  }
  unsafe { GlobalUnlock(h) }
  return (buf, n)
}

/** 剪贴板 PNG 原样落盘，返回 "路径\n宽x高" */
func clipSavePng(): String {
  let (p, n) = readClipFormatBytes(CLIP_FMT_PNG)
  if (p.isNull() || n < 24) {
    logLine("clip png fail: read n=${n}")
    return ""
  }
  if (readByteAt(p, 0) != UInt32(0x89) || readByteAt(p, 1) != UInt32(0x50)) {
    logLine("clip png fail: bad signature ${readByteAt(p, 0)},${readByteAt(p, 1)}")
    unsafe { LibC.free(p) }
    return ""
  }
  let w = Int64(readU32BE(p, 16))
  let hgt = Int64(readU32BE(p, 20))
  let hash = clipHashImg("image", p, n)
  let path = pathJoin(clipImgDir(), "img_${hash}.png")
  // 内容寻址：同 hash 文件已存在（内容相同）时不重写，也避免 GDI+ 缓存占用导致写失败
  var ok = true
  if (!pathExists(path)) {
    ok = writeFileBytes(path, p, n)
  }
  unsafe { LibC.free(p) }
  if (!ok) {
    logLine("clip png fail: write ${path}")
    return ""
  }
  return path + "\n" + w.toString() + "x" + hgt.toString()
}

/** CF_DIB 包一层 BMP 文件头落盘（免 GDI+ 编码），返回 "路径\n宽x高" */
func clipSaveDib(): String {
  let (p, n) = readClipFormatBytes(CF_DIB)
  if (p.isNull() || n < 40) {
    return ""
  }
  let biSize = Int64(readU32At(p, 0))
  if (biSize < 40 || biSize > n) {
    unsafe { LibC.free(p) }
    return ""
  }
  let bpp = Int64(readByteAt(p, 14)) | (Int64(readByteAt(p, 15)) << 8)
  let compression = Int64(readU32At(p, 16))
  let clrUsed = Int64(readU32At(p, 32))
  var pal: Int64 = 0
  if (bpp <= 8) {
    pal = (if (clrUsed > 0) { clrUsed } else { Int64(1) << bpp }) * 4
  } else if (clrUsed > 0) {
    pal = clrUsed * 4
  }
  var maskExtra: Int64 = 0
  if (compression == 3 && biSize == 40) {
    maskExtra = 12
  }
  let offBits = 14 + biSize + maskExtra + pal
  let widthRaw = Int64(readU32At(p, 4))
  let heightRaw = Int64(readU32At(p, 8))
  let total = 14 + n
  let buf = unsafe { LibC.malloc<UInt8>(count: total) }
  unsafe {
    buf.write(0, UInt8(0x42))
    buf.write(1, UInt8(0x4D))
  }
  putU32At(buf, 2, UInt32(total))
  putU32At(buf, 6, 0)
  putU32At(buf, 10, UInt32(offBits))
  var i: Int64 = 0
  while (i < n) {
    unsafe { buf.write(14 + i, unsafe { p.read(i) }) }
    i++
  }
  let hash = clipHashImg("image", buf, total)
  let path = pathJoin(clipImgDir(), "img_${hash}.bmp")
  var ok = true
  if (!pathExists(path)) {
    ok = writeFileBytes(path, buf, total)
  }
  unsafe { LibC.free(buf) }
  unsafe { LibC.free(p) }
  if (!ok) {
    return ""
  }
  let w = if (widthRaw > 2147483647) { 4294967296 - widthRaw } else { widthRaw }
  let hgt = if (heightRaw > 2147483647) { 4294967296 - heightRaw } else { heightRaw }
  return path + "\n" + w.toString() + "x" + hgt.toString()
}

/** 剪贴板需已打开：把内存块放入指定格式 */
func putClipboardBlock(fmt: UInt32, data: CPointer<UInt8>, n: Int64): Bool {
  let h = unsafe { GlobalAlloc(GMEM_MOVEABLE, UIntNative(n)) }
  if (h.isNull()) {
    return false
  }
  let dst = unsafe { GlobalLock(h) }
  if (dst.isNull()) {
    unsafe { GlobalFree(h) }
    return false
  }
  let dp = CPointer<UInt8>(dst)
  var i: Int64 = 0
  while (i < n) {
    unsafe { dp.write(i, unsafe { data.read(i) }) }
    i++
  }
  unsafe { GlobalUnlock(h) }
  let r = unsafe { SetClipboardData(fmt, h) }
  let ok = !r.isNull()
  if (!ok) {
    unsafe { GlobalFree(h) }
  }
  return ok
}

func copyImageToClipboard(path: String): Bool {
  if (!pathExists(path)) {
    return false
  }
  let isBmp = lowerAscii(path).endsWith(".bmp")
  let (data, n) = readFileBytes(path)
  if (data.isNull() || n <= 0) {
    return false
  }
  var ok = false
  if (isBmp) {
    if (n <= 14) {
      unsafe { LibC.free(data) }
      return false
    }
    // 剥离 BMP 文件头得到 CF_DIB
    let dib = unsafe { LibC.malloc<UInt8>(count: n - 14) }
    var i: Int64 = 0
    while (i < n - 14) {
      unsafe { dib.write(i, unsafe { data.read(14 + i) }) }
      i++
    }
    unsafe { LibC.free(data) }
    if (clipOpenRetry()) {
      unsafe { EmptyClipboard() }
      ok = putClipboardBlock(CF_DIB, dib, n - 14)
      unsafe { CloseClipboard() }
    }
    unsafe { LibC.free(dib) }
    return ok
  }
  // PNG：先解码出 HBITMAP（打开剪贴板前完成），再放 PNG + CF_BITMAP 双格式
  var hbm: CPointer<Unit> = CPointer<Unit>()
  let w = toWide(path)
  var img: CPointer<Unit> = CPointer<Unit>()
  unsafe { GdipCreateBitmapFromFile(w, inout img) }
  freeWide(w)
  if (!img.isNull()) {
    unsafe { GdipCreateHBITMAPFromBitmap(img, inout hbm, 0xFFFFFFFF) }
    unsafe { GdipDisposeImage(img) }
  }
  if (clipOpenRetry()) {
    unsafe { EmptyClipboard() }
    CLIP_FMT_PNG = clipFormatOf("PNG", CLIP_FMT_PNG)
    if (CLIP_FMT_PNG != 0 && CLIP_FMT_PNG != CLIP_FMT_UNSET) {
      ok = putClipboardBlock(CLIP_FMT_PNG, data, n)
    }
    if (!hbm.isNull()) {
      let r = unsafe { SetClipboardData(CF_BITMAP, hbm) }
      if (!r.isNull()) {
        ok = true
      } else {
        unsafe { DeleteObject(hbm) }
      }
    }
    unsafe { CloseClipboard() }
  } else if (!hbm.isNull()) {
    unsafe { DeleteObject(hbm) }
  }
  unsafe { LibC.free(data) }
  return ok
}

class ClipService {
  var st: Storage
  var lastHash: String = ""

  init(st: Storage) {
    this.st = st
  }

  func enabled(): Bool {
    return st.setting("clip.enabled", "true") != "false"
  }

  /** WM_CLIPBOARDUPDATE 时调用：抓取当前剪贴板内容入历史 */
  func capture(): Unit {
    if (!enabled()) {
      return
    }
    if (!clipOpenRetry()) {
      logLine("clip skip: open clipboard failed")
      return
    }
    var snap = ClipSnap()
    var excluded = false
    var exclReason = ""
    // 隐私标记一：显式要求监视器忽略
    CLIP_FMT_MONITOR = clipFormatOf("ExcludeClipboardContentFromMonitorProcessing", CLIP_FMT_MONITOR)
    if (CLIP_FMT_MONITOR != 0 && CLIP_FMT_MONITOR != CLIP_FMT_UNSET &&
      unsafe { IsClipboardFormatAvailable(CLIP_FMT_MONITOR) } != 0) {
      excluded = true
      exclReason = "monitor-exclude"
    }
    // 隐私标记二：老式剪贴板查看器忽略（部分密码管理器只设置这个）
    CLIP_FMT_IGNORE = clipFormatOf("Clipboard Viewer Ignore", CLIP_FMT_IGNORE)
    if (!excluded && CLIP_FMT_IGNORE != 0 && CLIP_FMT_IGNORE != CLIP_FMT_UNSET &&
      unsafe { IsClipboardFormatAvailable(CLIP_FMT_IGNORE) } != 0) {
      excluded = true
      exclReason = "viewer-ignore"
    }
    // 隐私标记三：明确声明不要进入历史
    CLIP_FMT_INCLUDE = clipFormatOf("CanIncludeInClipboardHistory", CLIP_FMT_INCLUDE)
    if (!excluded && CLIP_FMT_INCLUDE != 0 && CLIP_FMT_INCLUDE != CLIP_FMT_UNSET &&
      unsafe { IsClipboardFormatAvailable(CLIP_FMT_INCLUDE) } != 0) {
      let dh = unsafe { GetClipboardData(CLIP_FMT_INCLUDE) }
      if (!dh.isNull()) {
        let dp = unsafe { GlobalLock(dh) }
        if (!dp.isNull()) {
          if (unsafe { CPointer<UInt32>(dp).read(0) } == 0) {
            excluded = true
            exclReason = "no-history"
          }
          unsafe { GlobalUnlock(dh) }
        }
      }
    }
    if (!excluded) {
      if (unsafe { IsClipboardFormatAvailable(CF_HDROP) } != 0) {
        snap.kind = "files"
        snap.content = readClipFiles()
      } else if (unsafe { IsClipboardFormatAvailable(CF_UNICODETEXT) } != 0) {
        snap.kind = "text"
        snap.content = readClipText()
      } else {
        CLIP_FMT_PNG = clipFormatOf("PNG", CLIP_FMT_PNG)
        let pngAvail = CLIP_FMT_PNG != 0 && CLIP_FMT_PNG != CLIP_FMT_UNSET &&
          unsafe { IsClipboardFormatAvailable(CLIP_FMT_PNG) } != 0
        logLine("clip img probe fmt=${CLIP_FMT_PNG} png=${pngAvail} dib=${unsafe { IsClipboardFormatAvailable(CF_DIB) }}")
        if (pngAvail) {
          snap.kind = "image"
          snap.content = clipSavePng()
        }
        if (snap.content.isEmpty() && unsafe { IsClipboardFormatAvailable(CF_DIB) } != 0) {
          snap.kind = "image"
          snap.content = clipSaveDib()
        }
        if (snap.content.isEmpty()) {
          snap.kind = ""
        }
      }
    }
    unsafe { CloseClipboard() }
    if (excluded) {
      logLine("clip skip: excluded by source app (${exclReason})")
      return
    }
    if (snap.kind.isEmpty() || snap.content.isEmpty()) {
      return
    }
    let hash = clipHash(snap.kind, snap.content)
    if (hash == lastHash) {
      return
    }
    lastHash = hash
    st.clipAdd(snap.kind, snap.content, hash)
    logLine("clip add kind=${snap.kind} chars=${Int64(snap.content.toRuneArray().size)}")
  }

  func copyTextToClipboard(s: String): Bool {
    let w = toWide(s)
    let n = wideLen(w)
    let h = unsafe { GlobalAlloc(GMEM_MOVEABLE, UIntNative((n + 1) * 2)) }
    if (h.isNull()) {
      freeWide(w)
      return false
    }
    let dst = unsafe { GlobalLock(h) }
    if (dst.isNull()) {
      unsafe { GlobalFree(h) }
      freeWide(w)
      return false
    }
    let dp = CPointer<UInt16>(dst)
    var i: Int64 = 0
    while (i < n) {
      unsafe { dp.write(i, unsafe { w.read(i) }) }
      i++
    }
    unsafe { dp.write(n, UInt16(0)) }
    unsafe { GlobalUnlock(h) }
    freeWide(w)
    if (!clipOpenRetry()) {
      unsafe { GlobalFree(h) }
      return false
    }
    unsafe { EmptyClipboard() }
    let r = unsafe { SetClipboardData(CF_UNICODETEXT, h) }
    let ok = !r.isNull()
    unsafe { CloseClipboard() }
    if (!ok) {
      unsafe { GlobalFree(h) }
      logLine("clip write text failed")
    }
    return ok
  }

  func copyFilesToClipboard(paths: ArrayList<String>): Bool {
    var units: Int64 = 0
    for (p in paths) {
      units += wideUnitsOf(p) + 1
    }
    let total = 20 + units * 2 + 2
    let h = unsafe { GlobalAlloc(GMEM_MOVEABLE, UIntNative(total)) }
    if (h.isNull()) {
      return false
    }
    var base = unsafe { GlobalLock(h) }
    if (base.isNull()) {
      unsafe { GlobalFree(h) }
      return false
    }
    let buf = CPointer<UInt8>(base)
    let wp = CPointer<UInt16>(base)
    var off: Int64 = 0
    while (off < total) {
      unsafe { buf.write(off, UInt8(0)) }
      off++
    }
    putU32(buf, 0, 20)
    putU32(buf, 4, 1) // fWide=TRUE，位于 byte 16
    var charIdx: Int64 = 10
    for (p in paths) {
      let w = toWide(p)
      let n = wideLen(w)
      var k: Int64 = 0
      while (k < n) {
        unsafe { wp.write(charIdx + k, unsafe { w.read(k) }) }
        k++
      }
      charIdx += n + 1
      freeWide(w)
    }
    unsafe { wp.write(charIdx, UInt16(0)) }
    unsafe { GlobalUnlock(h) }
    if (!clipOpenRetry()) {
      unsafe { GlobalFree(h) }
      return false
    }
    unsafe { EmptyClipboard() }
    let r = unsafe { SetClipboardData(CF_HDROP, h) }
    let ok = !r.isNull()
    unsafe { CloseClipboard() }
    if (!ok) {
      unsafe { GlobalFree(h) }
      logLine("clip write files failed")
    }
    return ok
  }

  func copyEntryToClipboard(e: ClipEntry): Bool {
    if (e.kind == "image") {
      return copyImageToClipboard(clipContentPath(e.content))
    }
    if (e.kind == "files") {
      let paths = ArrayList<String>()
      for (line in splitText(e.content, r'\n')) {
        let t = line.trimAscii()
        if (!t.isEmpty()) {
          paths.add(t)
        }
      }
      if (paths.isEmpty()) {
        return false
      }
      return copyFilesToClipboard(paths)
    }
    return copyTextToClipboard(e.content)
  }

  /** 纯文本写回：文本原样、文件取路径、图片不支持 */
  func copyEntryAsText(e: ClipEntry): Bool {
    if (e.kind == "image") {
      return false
    }
    var s = e.content
    if (e.kind == "files") {
      s = ""
      for (line in splitText(e.content, r'\n')) {
        let t = line.trimAscii()
        if (!t.isEmpty()) {
          if (!s.isEmpty()) {
            s += "\n"
          }
          s += t
        }
      }
      if (s.isEmpty()) {
        return false
      }
    }
    return copyTextToClipboard(s)
  }
}

func wideUnitsOf(s: String): Int64 {
  var n: Int64 = 0
  for (r in s.toRuneArray()) {
    if (UInt32(r) > 0xFFFF) {
      n += 2
    } else {
      n++
    }
  }
  return n
}
