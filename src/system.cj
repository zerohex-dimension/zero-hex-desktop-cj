package zhex

import std.collection.*
import std.convert.*

/* ==================== 数据目录 / 单实例 ==================== */

func appDataDir(): String {
  let local = envVar("LOCALAPPDATA")
  let dir = if (local.isEmpty()) { pathJoin(envVar("USERPROFILE"), ".zero-hex") } else { pathJoin(local, "ZeroHex") }
  ensureDir(dir)
  return dir
}

func dbFilePath(): String {
  return pathJoin(appDataDir(), "zero-hex.db")
}

const APP_TITLE: String = "零进制 快捷桌面"
const APP_VERSION: String = "1.0.0"

var INSTANCE_MUTEX: CPointer<Unit> = CPointer<Unit>()

/** 已有实例返回 false（命名互斥体 ERROR_ALREADY_EXISTS=183） */
func acquireSingleInstance(): Bool {
  let name = toWide("Local\\ZeroHexDesktopCJ")
  INSTANCE_MUTEX = unsafe { CreateMutexW(CPointer<Unit>(), 1, name) }
  freeWide(name)
  return unsafe { GetLastError() } != 183
}

func exePath(): String {
  let buf = unsafe { LibC.malloc<UInt16>(count: 520) }
  let n = unsafe { GetModuleFileNameW(CPointer<Unit>(), buf, 520) }
  var s = ""
  if (n > 0) {
    s = fromWide(buf)
  }
  unsafe { LibC.free(buf) }
  return s
}

func zeroBuf(n: Int64): CPointer<UInt8> {
  let p = unsafe { LibC.malloc<UInt8>(count: n) }
  var i: Int64 = 0
  while (i < n) {
    unsafe { p.write(i, UInt8(0)) }
    i++
  }
  return p
}

func freeBuf(p: CPointer<UInt8>): Unit {
  if (!p.isNull()) {
    unsafe { LibC.free(p) }
  }
}

func putPtr(buf: CPointer<UInt8>, idx: Int64, p: CPointer<Unit>): Unit {
  unsafe { CPointer<CPointer<Unit>>(buf).write(idx, p) }
}

func getPtr(buf: CPointer<UInt8>, idx: Int64): CPointer<Unit> {
  return unsafe { CPointer<CPointer<Unit>>(buf).read(idx) }
}

func putU32(buf: CPointer<UInt8>, idx: Int64, v: UInt32): Unit {
  unsafe { CPointer<UInt32>(buf).write(idx, v) }
}

func putI32(buf: CPointer<UInt8>, idx: Int64, v: Int32): Unit {
  unsafe { CPointer<Int32>(buf).write(idx, v) }
}

func putU16(buf: CPointer<UInt8>, idx: Int64, v: UInt16): Unit {
  unsafe { CPointer<UInt16>(buf).write(idx, v) }
}

/* ==================== 图标 ==================== */

var ICON_CACHE: HashMap<String, CPointer<Unit>> = HashMap<String, CPointer<Unit>>()

func iconKeyOf(path: String): String {
  let ext = lowerAscii(extOf(path))
  if (ext == "exe" || ext == "lnk" || ext == "ico" || ext == "msc" || ext == "msi") {
    return lowerAscii(path)
  }
  if (ext.isEmpty()) {
    return lowerAscii(path)
  }
  return ext
}

/** 文件关联大图标；目录返回空指针（界面用文件夹占位图） */
func fileIcon(path: String): CPointer<Unit> {
  if (isDirPath(path)) {
    return CPointer<Unit>()
  }
  let key = iconKeyOf(path)
  if (ICON_CACHE.contains(key)) {
    return ICON_CACHE[key]
  }
  var icon = CPointer<Unit>()
  let w = toWide(path)
  let buf = zeroBuf(1024)
  let ok = unsafe { SHGetFileInfoW(w, 0, buf, 1024, SHGFI_ICON | SHGFI_LARGEICON) }
  if (ok != 0) {
    icon = getPtr(buf, 0)
  }
  freeBuf(buf)
  if (icon.isNull()) {
    var lg: CPointer<Unit> = CPointer<Unit>()
    let n = unsafe { ExtractIconExW(w, 0, inout lg, CPointer<CPointer<Unit>>(), 1) }
    if (n > 0) {
      icon = lg
    }
  }
  freeWide(w)
  ICON_CACHE[key] = icon
  return icon
}

func appIcon(): CPointer<Unit> {
  let i = fileIcon(exePath())
  if (!i.isNull()) {
    return i
  }
  return unsafe { LoadIconW(CPointer<Unit>(), UIntNative(32512)) }
}

/** exe 内嵌的应用图标（资源 id 1）；未嵌入时返回空 */
func resourceIcon(): CPointer<Unit> {
  let inst = unsafe { GetModuleHandleW(CPointer<UInt16>()) }
  return unsafe { LoadIconW(inst, UIntNative(1)) }
}

/* ==================== Shell 启动 ==================== */

/**
 * ShellExecuteEx 统一入口（ShellExecuteW 的返回值是 HINSTANCE，无法比较大小，
 * 这里用 Ex 版本拿 BOOL + GetLastError）。
 */
func shellExec(verb: String, file: String, target: String, show: Int32): Int32 {
  let buf = zeroBuf(112)
  putU32(buf, 0, 112) // cbSize
  putU32(buf, 1, 0x00000400) // fMask = SEE_MASK_FLAG_NO_UI
  var wv = CPointer<UInt16>()
  if (!verb.isEmpty()) {
    wv = toWide(verb)
    putPtr(buf, 2, CPointer<Unit>(wv))
  }
  let wf = toWide(file)
  putPtr(buf, 3, CPointer<Unit>(wf))
  var wp = CPointer<UInt16>()
  if (!target.isEmpty()) {
    wp = toWide(target)
    putPtr(buf, 4, CPointer<Unit>(wp))
  }
  putI32(buf, 12, show)
  let ok = unsafe { ShellExecuteExW(buf) }
  let err = unsafe { GetLastError() }
  if (!wv.isNull()) {
    freeWide(wv)
  }
  freeWide(wf)
  if (!wp.isNull()) {
    freeWide(wp)
  }
  freeBuf(buf)
  if (ok != 0) {
    return 0
  }
  return Int32(err)
}

/** 打开文件/目录/URL/shell: 命名空间；成功返回空串 */
func openTarget(target: String): String {
  let rc = shellExec("", target, "", 1)
  if (rc == 0) {
    return ""
  }
  return "打开失败（错误码 ${rc}）: ${target}"
}

func runAsAdmin(path: String): String {
  if (!pathExists(path)) {
    return "目标不存在: ${path}"
  }
  let rc = shellExec("runas", path, "", 1)
  if (rc == 0) {
    return ""
  }
  if (rc == 1223) {
    return "已取消管理员授权"
  }
  return "管理员启动失败（错误码 ${rc}）"
}

func openLocation(path: String): String {
  if (isDirPath(path)) {
    return openTarget(path)
  }
  let rc = shellExec("open", "explorer.exe", "/select,\"${path}\"", 1)
  if (rc == 0) {
    return ""
  }
  return "打开位置失败（错误码 ${rc}）"
}

func showProperties(path: String): String {
  let buf = zeroBuf(112)
  putU32(buf, 0, 112) // cbSize
  putU32(buf, 1, 0x0000000C) // fMask = INVOKEIDLIST|FLAG_NO_UI
  let verb = toWide("properties")
  let file = toWide(path)
  putPtr(buf, 2, CPointer<Unit>(verb))
  putPtr(buf, 3, CPointer<Unit>(file))
  putI32(buf, 12, 1)
  let ok = unsafe { ShellExecuteExW(buf) }
  let err = unsafe { GetLastError() }
  freeWide(verb)
  freeWide(file)
  freeBuf(buf)
  if (ok != 0) {
    return ""
  }
  return "打开属性失败（错误码 ${err}）"
}

/* ==================== 删除 ==================== */

func wideDouble(s: String): CPointer<UInt16> {
  let w = toWide(s)
  let n = wideLen(w)
  let p = unsafe { LibC.malloc<UInt16>(count: n + 2) }
  var i: Int64 = 0
  while (i < n) {
    unsafe { p.write(i, unsafe { w.read(i) }) }
    i++
  }
  unsafe { p.write(n, UInt16(0)) }
  unsafe { p.write(n + 1, UInt16(0)) }
  freeWide(w)
  return p
}

/** 移入回收站；成功返回空串 */
func recyclePath(path: String): String {
  let buf = zeroBuf(56)
  putU32(buf, 2, 3) // wFunc = FO_DELETE
  let from = wideDouble(path)
  putPtr(buf, 2, CPointer<Unit>(from))
  putU16(buf, 16, UInt16(0x455)) // ALLOWUNDO|NOCONFIRMATION|SILENT|NOERRORUI
  let rc = unsafe { SHFileOperationW(buf) }
  freeWide(from)
  freeBuf(buf)
  if (rc != 0) {
    return "回收站操作失败（错误码 ${rc}），文件可能被占用"
  }
  if (pathExists(path)) {
    return "系统未接管该文件，请重试或先关闭占用它的程序"
  }
  return ""
}

func deleteForever(path: String): String {
  if (isDirPath(path)) {
    deleteTree(path)
    if (pathExists(path)) {
      return "删除失败，目录可能被占用"
    }
    return ""
  }
  let w = toWide(path)
  let ok = unsafe { DeleteFileW(w) }
  freeWide(w)
  if (ok == 0) {
    return "删除失败，文件可能被占用"
  }
  return ""
}

/* ==================== 开机自启（HKCU Run） ==================== */

const HKEY_CURRENT_USER: IntNative = 0x80000001
const KEY_QUERY_VALUE: UInt32 = 0x0001


const RUN_SUBKEY: String = "Software\\Microsoft\\Windows\\CurrentVersion\\Run"
const RUN_VALUE: String = "ZeroHexDesktop"

func autoStartCommand(hidden: Bool): String {
  let cmd = "\"${exePath()}\""
  return if (hidden) { cmd + " --hidden" } else { cmd }
}

func autoStartSet(on: Bool, hidden: Bool): String {
  var key: CPointer<Unit> = CPointer<Unit>()
  let sub = toWide(RUN_SUBKEY)
  let rc = unsafe { RegOpenKeyExW(HKEY_CURRENT_USER, sub, 0, KEY_SET_VALUE, inout key) }
  freeWide(sub)
  if (rc != 0) {
    return "无法写入注册表（错误码 ${rc}）"
  }
  let name = toWide(RUN_VALUE)
  var err = ""
  if (on) {
    let val = toWide(autoStartCommand(hidden))
    let n = wideLen(val)
    let setRc = unsafe { RegSetValueExW(key, name, 0, REG_SZ, CPointer<UInt8>(val), UInt32((n + 1) * 2)) }
    if (setRc != 0) {
      err = "写入自启注册表失败（错误码 ${setRc}）"
    }
    freeWide(val)
  } else {
    let delRc = unsafe { RegDeleteValueW(key, name) }
    if (delRc != 0 && delRc != 2) {
      err = "删除自启注册表失败（错误码 ${delRc}）"
    }
  }
  freeWide(name)
  unsafe { RegCloseKey(key) }
  return err
}

func autoStartRegistered(): Bool {
  var key: CPointer<Unit> = CPointer<Unit>()
  let sub = toWide(RUN_SUBKEY)
  let rc = unsafe { RegOpenKeyExW(HKEY_CURRENT_USER, sub, 0, KEY_QUERY_VALUE, inout key) }
  freeWide(sub)
  if (rc != 0) {
    return false
  }
  let name = toWide(RUN_VALUE)
  let q = unsafe { RegQueryValueExW(key, name, CPointer<UInt32>(), CPointer<UInt32>(), CPointer<UInt8>(), CPointer<UInt32>()) }
  freeWide(name)
  unsafe { RegCloseKey(key) }
  return q == 0
}

/* ==================== MD5（别名键需要与旧版一致） ==================== */

func rotl32(x: Int64, s: Int64): Int64 {
  return ((x << s) | (x >> (32 - s))) & 0xFFFFFFFF
}

func hex32(v: Int64): String {
  const DIGITS = "0123456789abcdef"
  let digits = DIGITS.toRuneArray()
  var out = ""
  var k: Int64 = 0
  while (k < 4) {
    let byte = (v >> (8 * k)) & 0xFF
    out += digits[Int64((byte >> 4) & 0xF)].toString()
    out += digits[Int64(byte & 0xF)].toString()
    k++
  }
  return out
}

func md5Hex(text: String): String {
  let K: Array<Int64> = [
    0xd76aa478, 0xe8c7b756, 0x242070db, 0xc1bdceee, 0xf57c0faf, 0x4787c62a, 0xa8304613, 0xfd469501,
    0x698098d8, 0x8b44f7af, 0xffff5bb1, 0x895cd7be, 0x6b901122, 0xfd987193, 0xa679438e, 0x49b40821,
    0xf61e2562, 0xc040b340, 0x265e5a51, 0xe9b6c7aa, 0xd62f105d, 0x02441453, 0xd8a1e681, 0xe7d3fbc8,
    0x21e1cde6, 0xc33707d6, 0xf4d50d87, 0x455a14ed, 0xa9e3e905, 0xfcefa3f8, 0x676f02d9, 0x8d2a4c8a,
    0xfffa3942, 0x8771f681, 0x6d9d6122, 0xfde5380c, 0xa4beea44, 0x4bdecfa9, 0xf6bb4b60, 0xbebfbc70,
    0x289b7ec6, 0xeaa127fa, 0xd4ef3085, 0x04881d05, 0xd9d4d039, 0xe6db99e5, 0x1fa27cf8, 0xc4ac5665,
    0xf4292244, 0x432aff97, 0xab9423a7, 0xfc93a039, 0x655b59c3, 0x8f0ccc92, 0xffeff47d, 0x85845dd1,
    0x6fa87e4f, 0xfe2ce6e0, 0xa3014314, 0x4e0811a1, 0xf7537e82, 0xbd3af235, 0x2ad7d2bb, 0xeb86d391]
  let S: Array<Int64> = [
    7, 12, 17, 22, 7, 12, 17, 22, 7, 12, 17, 22, 7, 12, 17, 22,
    5, 9, 14, 20, 5, 9, 14, 20, 5, 9, 14, 20, 5, 9, 14, 20,
    4, 11, 16, 23, 4, 11, 16, 23, 4, 11, 16, 23, 4, 11, 16, 23,
    6, 10, 15, 21, 6, 10, 15, 21, 6, 10, 15, 21, 6, 10, 15, 21]
  let msg = ArrayList<Int64>()
  let bytes = text.toArray()
  for (b in bytes) {
    msg.add(Int64(b))
  }
  let bitLen = Int64(bytes.size) * 8
  msg.add(0x80)
  while (msg.size % 64 != 56) {
    msg.add(0)
  }
  var len = bitLen
  var li = 0
  while (li < 8) {
    msg.add(len & 0xFF)
    len = len >> 8
    li++
  }
  var a0: Int64 = 0x67452301
  var b0: Int64 = 0xefcdab89
  var c0: Int64 = 0x98badcfe
  var d0: Int64 = 0x10325476
  var off: Int64 = 0
  let total = msg.size
  while (off < total) {
    let m = ArrayList<Int64>()
    var j: Int64 = 0
    while (j < 16) {
      let i0 = off + j * 4
      let v = msg[i0] | (msg[i0 + 1] << 8) | (msg[i0 + 2] << 16) | (msg[i0 + 3] << 24)
      m.add(v & 0xFFFFFFFF)
      j++
    }
    var a = a0
    var b = b0
    var c = c0
    var d = d0
    var i: Int64 = 0
    while (i < 64) {
      var f: Int64 = 0
      var g: Int64 = 0
      if (i < 16) {
        f = (b & c) | ((0xFFFFFFFF - b) & d)
        g = i
      } else if (i < 32) {
        f = (d & b) | ((0xFFFFFFFF - d) & c)
        g = (5 * i + 1) % 16
      } else if (i < 48) {
        f = b ^ c ^ d
        g = (3 * i + 5) % 16
      } else {
        f = c ^ (b | (0xFFFFFFFF - d))
        g = (7 * i) % 16
      }
      f = (f + a + K[i] + m[g]) & 0xFFFFFFFF
      a = d
      d = c
      c = b
      b = (b + rotl32(f, S[i])) & 0xFFFFFFFF
      i++
    }
    a0 = (a0 + a) & 0xFFFFFFFF
    b0 = (b0 + b) & 0xFFFFFFFF
    c0 = (c0 + c) & 0xFFFFFFFF
    d0 = (d0 + d) & 0xFFFFFFFF
    off += 64
  }
  return hex32(a0) + hex32(b0) + hex32(c0) + hex32(d0)
}

/** 与 IconExtractor.cacheKey 一致：小写路径 md5 前 16 位 */
func aliasKey(path: String): String {
  let h = md5Hex(lowerAscii(path))
  return "ui.alias." + h[0..16]
}

/* ==================== .lnk 目标解析 ==================== */

func guidBytes(d1: UInt32): CPointer<UInt8> {
  let b = zeroBuf(16)
  unsafe { CPointer<UInt32>(b).write(0, d1) }
  unsafe { CPointer<UInt8>(b).write(8, UInt8(0xC0)) }
  unsafe { CPointer<UInt8>(b).write(15, UInt8(0x46)) }
  return b
}

func comMethod(obj: CPointer<Unit>, idx: Int64): CPointer<Unit> {
  let vt = unsafe { CPointer<CPointer<Unit>>(obj).read(0) }
  return unsafe { CPointer<CPointer<Unit>>(vt).read(idx) }
}

func comRelease(obj: CPointer<Unit>): Unit {
  if (obj.isNull()) {
    return
  }
  let f = CFunc<(CPointer<Unit>) -> UInt32>(comMethod(obj, 2))
  unsafe { f(obj) }
}

/** .lnk → 真实目标路径；非 lnk、解析失败或目标不存在返回空串 */
func resolveLnkTarget(path: String): String {
  if (lowerAscii(extOf(path)) != "lnk" || !pathExists(path)) {
    return ""
  }
  let clsid = guidBytes(0x00021401)
  let iidLink = guidBytes(0x000214F9)
  let lc = zeroBuf(8)
  let hr = unsafe { CoCreateInstance(clsid, CPointer<Unit>(), 1, iidLink, CPointer<CPointer<Unit>>(lc)) }
  let link = getPtr(lc, 0)
  freeBuf(lc)
  freeBuf(clsid)
  freeBuf(iidLink)
  if (hr != 0 || link.isNull()) {
    return ""
  }
  let iidPf = guidBytes(0x0000010B)
  let qc = zeroBuf(8)
  let qi = CFunc<(CPointer<Unit>, CPointer<UInt8>, CPointer<CPointer<Unit>>) -> Int32>(comMethod(link, 0))
  let qhr = unsafe { qi(link, iidPf, CPointer<CPointer<Unit>>(qc)) }
  let pf = getPtr(qc, 0)
  freeBuf(qc)
  freeBuf(iidPf)
  if (qhr != 0 || pf.isNull()) {
    comRelease(link)
    return ""
  }
  // IPersistFile: 0-2 IUnknown, 3 GetClassID, 4 IsDirty, 5 Load, 6 Save
  let load = CFunc<(CPointer<Unit>, CPointer<UInt16>, UInt32) -> Int32>(comMethod(pf, 5))
  let w = toWide(path)
  let lhr = unsafe { load(pf, w, 0) }
  freeWide(w)
  comRelease(pf)
  var out = ""
  if (lhr == 0) {
    // 先 Resolve：部分链接的 IDList 在解析前取不到（S_FALSE 也继续尝试）
    let resolve = CFunc<(CPointer<Unit>, CPointer<Unit>, UInt32) -> Int32>(comMethod(link, 19))
    let rhr = unsafe { resolve(link, CPointer<Unit>(), 0x1 | 0x10) }
    if (rhr < 0) {
      logLine("lnk resolve failed hr=${rhr} path=${path}")
    }
    let buf = unsafe { LibC.malloc<UInt16>(count: 260) }
    unsafe { buf.write(0, UInt16(0)) }
    var ok = false
    let ic = zeroBuf(8)
    let getIdList = CFunc<(CPointer<Unit>, CPointer<CPointer<Unit>>) -> Int32>(comMethod(link, 4))
    let ihr = unsafe { getIdList(link, CPointer<CPointer<Unit>>(ic)) }
    let pidl = getPtr(ic, 0)
    freeBuf(ic)
    if (ihr == 0 && !pidl.isNull()) {
      ok = unsafe { SHGetPathFromIDListW(pidl, buf) } != 0
      unsafe { CoTaskMemFree(pidl) }
    }
    if (!ok) {
      let pfd = zeroBuf(640)
      let getPath = CFunc<(CPointer<Unit>, CPointer<UInt16>, Int32, CPointer<UInt8>, UInt32) -> Int32>(comMethod(link, 3))
      ok = unsafe { getPath(link, buf, 260, pfd, 0) } == 0
      freeBuf(pfd)
    }
    if (ok) {
      out = fromWide(buf)
    }
    unsafe { LibC.free(buf) }
  }
  comRelease(link)
  if (out.isEmpty() || !pathExists(out)) {
    return ""
  }
  return out
}

/** 启动时把历史数据里存成 .lnk 的快捷方式落成真实目标 */
func healLnkShortcuts(st: Storage): Unit {
  for (a in st.shortcuts()) {
    if (a.kind != "app" || lowerAscii(extOf(a.targetPath)) != "lnk") {
      continue
    }
    let t = resolveLnkTarget(a.targetPath)
    if (t.isEmpty() || sameText(t, a.targetPath)) {
      continue
    }
    st.updateShortcutTarget(a.id, t)
    logLine("heal lnk ${a.id}: ${a.targetPath} -> ${t}")
  }
}

/* ==================== 快捷键解析 ==================== */

func splitText(s: String, sep: Rune): ArrayList<String> {
  let out = ArrayList<String>()
  var cur = ""
  for (r in s.toRuneArray()) {
    if (r == sep) {
      out.add(cur)
      cur = ""
    } else {
      cur += r.toString()
    }
  }
  out.add(cur)
  return out
}

/** 成功返回 (mods<<32)|vk，失败返回 -1 */
func parseHotkey(spec: String): Int64 {
  if (spec.isEmpty()) {
    return -1
  }
  var mods: Int64 = 0
  var vk: Int64 = -1
  for (tok in splitText(spec.trimAscii().toAsciiUpper(), r'+')) {
    let t = tok.trimAscii()
    if (t == "CTRL" || t == "CONTROL") {
      mods = mods | 2
    } else if (t == "ALT" || t == "OPTION") {
      mods = mods | 1
    } else if (t == "SHIFT") {
      mods = mods | 4
    } else if (t == "WIN" || t == "META") {
      mods = mods | 8
    } else if (vk < 0) {
      vk = mainVk(t)
    } else {
      return -1
    }
  }
  if (vk < 0 || mods == 0) {
    return -1
  }
  return (mods << 32) | vk
}

func mainVk(t: String): Int64 {
  if (t == "SPACE") {
    return 0x20
  }
  let chars = t.toRuneArray()
  if (chars.size == 1) {
    let cp = Int64(UInt32(chars[0]))
    if ((cp >= 48 && cp <= 57) || (cp >= 65 && cp <= 90)) {
      return cp
    }
    return -1
  }
  if (chars.size >= 2 && chars.size <= 3 && chars[0] == r'F') {
    try {
      let n = Int64.parse(runesSlice(t, 1, t.toRuneArray().size))
      if (n >= 1 && n <= 12) {
        return 0x70 + n - 1
      }
    } catch (e: Exception) {
      return -1
    }
  }
  return -1
}

/** 当前按下的修饰键位掩码（对应 RegisterHotKey 的 MOD_ALT/CONTROL/SHIFT/WIN） */
func hkMods(): Int64 {
  var m: Int64 = 0
  if ((Int64(unsafe { GetKeyState(0x11) }) & 0x8000) != 0) { m |= 2 }
  if ((Int64(unsafe { GetKeyState(0x12) }) & 0x8000) != 0) { m |= 1 }
  if ((Int64(unsafe { GetKeyState(0x10) }) & 0x8000) != 0) { m |= 4 }
  if ((Int64(unsafe { GetKeyState(0x5B) }) & 0x8000) != 0 || (Int64(unsafe { GetKeyState(0x5C) }) & 0x8000) != 0) { m |= 8 }
  return m
}

/** 主键名称（与 parseHotkey 的解析对应）；不支持返回空串 */
func hkKeyName(vk: Int32): String {
  if (vk == 0x20) {
    return "SPACE"
  }
  if (vk >= 0x30 && vk <= 0x39) {
    // VK 码与 ASCII 一致；注意 String 下标返回字节，必须先转 Rune
    return Rune(UInt32(vk)).toString()
  }
  if (vk >= 0x41 && vk <= 0x5A) {
    return Rune(UInt32(vk)).toString()
  }
  if (vk >= 0x70 && vk <= 0x7B) {
    return "F${vk - 0x70 + 1}"
  }
  return ""
}

/** 修饰键部分文本，如 "CTRL+ALT+"（按固定顺序） */
func hkModSpec(m: Int64): String {
  var spec = ""
  if ((m & 2) != 0) { spec += "CTRL+" }
  if ((m & 1) != 0) { spec += "ALT+" }
  if ((m & 4) != 0) { spec += "SHIFT+" }
  if ((m & 8) != 0) { spec += "WIN+" }
  return spec
}

/** 两个快捷键文本是否表示同一组合 */
func sameHotkey(a: String, b: String): Bool {
  let pa = parseHotkey(a)
  return pa >= 0 && pa == parseHotkey(b)
}

/** 在 owner 上试注册一次并立即注销；false 表示组合已被其他程序占用 */
func hotkeyFree(owner: CPointer<Unit>, spec: String): Bool {
  let hk = parseHotkey(spec)
  if (hk < 0) {
    return false
  }
  let mods = UInt32((hk >> 32) & 0xFF)
  let vk = UInt32(hk & 0xFFFF)
  let ok = unsafe { RegisterHotKey(owner, 9100, mods, vk) } != 0
  if (!ok) {
    logLine("hotkeyFree deny: ${spec} mods=${mods} vk=${vk} err=${unsafe { GetLastError() }}")
  }
  if (ok) {
    unsafe { UnregisterHotKey(owner, 9100) }
  }
  return ok
}

/* ==================== 桌面助手：文件收纳 ==================== */

var DESK_GROUPS: Array<String> = ["文件夹", "文档", "图片", "音乐", "视频", "压缩包", "程序", "其他"]

var EXT_GROUP: HashMap<String, String> = HashMap<String, String>()

func initExtGroup(): Unit {
  if (!EXT_GROUP.isEmpty()) {
    return
  }
  putGroup("文档", ["doc", "docx", "xls", "xlsx", "ppt", "pptx", "pdf", "txt", "md", "csv",
    "wps", "et", "dps", "ofd", "rtf", "json", "xml", "log", "ini"])
  putGroup("图片", ["png", "jpg", "jpeg", "gif", "bmp", "webp", "ico", "svg", "tiff", "heic", "raw"])
  putGroup("音乐", ["mp3", "wav", "flac", "aac", "ogg", "m4a", "wma", "mid"])
  putGroup("视频", ["mp4", "avi", "mkv", "mov", "wmv", "flv", "webm", "m4v", "ts"])
  putGroup("压缩包", ["zip", "rar", "7z", "tar", "gz", "bz2", "xz", "iso", "cab"])
  putGroup("程序", ["exe", "msi", "lnk", "appx", "msix", "bat", "cmd", "ps1", "jar", "msc"])
}

func putGroup(group: String, exts: Array<String>): Unit {
  for (e in exts) {
    EXT_GROUP[e] = group
  }
}

func groupOfName(name: String): String {
  initExtGroup()
  if (!extOf(name).isEmpty()) {
    let g = EXT_GROUP.get(lowerAscii(extOf(name)))
    if (g.isSome()) {
      return g.getOrThrow()
    }
  }
  return "其他"
}

func groupOfPath(p: String): String {
  if (isDirPath(p)) {
    return "文件夹"
  }
  return groupOfName(fileNameOf(p))
}

class DeskEntry {
  var path: String = ""
  var name: String = ""
  var group: String = ""
  var directory: Bool = false
}

class DeskGroup {
  var name: String = ""
  var entries: ArrayList<DeskEntry> = ArrayList<DeskEntry>()
}

class DeskRule {
  var enabled: Bool = true
  var kind: String = "EXT" // EXT: 按扩展名；NAME: 名称含关键词
  var pattern: String = ""
  var group: String = ""
}

/** 关键词拆分：逗号、分号（含全角）、空格、制表、顿号、竖线都算分隔 */
func splitRuleKeys(p: String): ArrayList<String> {
  let out = ArrayList<String>()
  var cur = ""
  for (r in p.toRuneArray()) {
    let c = Int64(UInt32(r))
    let sep = c == 44 || c == 59 || c == 32 || c == 9 || c == 12289 || c == 124 || c == 65292 || c == 65307
    if (sep) {
      let v = cur.trimAscii()
      if (!v.isEmpty()) {
        out.add(v)
      }
      cur = ""
    } else {
      cur += r.toString()
    }
  }
  let v = cur.trimAscii()
  if (!v.isEmpty()) {
    out.add(v)
  }
  return out
}

/** 扩展名关键词归一：去掉前置的 * 和 . ，转小写 */
func extRuleKey(k0: String): String {
  var s = k0.trimAscii()
  var go = true
  while (go && !s.isEmpty()) {
    let rs = s.toRuneArray()
    let c = Int64(UInt32(rs[0]))
    if (c == 42 || c == 46) {
      s = runesSlice(s, 1, rs.size)
    } else {
      go = false
    }
  }
  return lowerAscii(s)
}

func ruleMatches(r: DeskRule, name: String, isDir: Bool): Bool {
  if (r.kind == "EXT") {
    if (isDir) {
      return false
    }
    let e = lowerAscii(extOf(name))
    if (e.isEmpty()) {
      return false
    }
    for (k in splitRuleKeys(r.pattern)) {
      if (extRuleKey(k) == e) {
        return true
      }
    }
    return false
  }
  let n = lowerAscii(name)
  for (k in splitRuleKeys(r.pattern)) {
    if (quickContains(n, lowerAscii(k))) {
      return true
    }
  }
  return false
}

func ruleDesc(r: DeskRule): String {
  let what = if (r.kind == "EXT") { "扩展名 " + r.pattern } else { "名称含 " + r.pattern }
  return "${what} → ${r.group}"
}

class SweepResult {
  var moved: Int64 = 0
  var failed: ArrayList<String> = ArrayList<String>()
}

class UndoResult {
  var had: Bool = false
  var restored: Int64 = 0
  var total: Int64 = 0
  var timeText: String = ""
  var failed: ArrayList<String> = ArrayList<String>()
}

func lessText(a: String, b: String): Bool {
  let x = lowerAscii(a).toRuneArray()
  let y = lowerAscii(b).toRuneArray()
  var i = 0
  while (i < x.size && i < y.size) {
    let c1 = Int64(UInt32(x[i]))
    let c2 = Int64(UInt32(y[i]))
    if (c1 != c2) {
      return c1 < c2
    }
    i++
  }
  return x.size < y.size
}

func skipDeskName(name: String, hidden: Bool): Bool {
  if (hidden) {
    return true
  }
  let n = lowerAscii(name)
  return n == "desktop.ini" || n == "thumbs.db"
}

class DeskService {
  var st: Storage

  init(st: Storage) {
    this.st = st
  }

  func enabled(): Bool {
    return st.setting("ui.desk.enabled", "false") == "true"
  }

  func setEnabled(v: Bool): Unit {
    st.putSetting("ui.desk.enabled", if (v) { "true" } else { "false" })
  }

  func baseDir(): String {
    return st.setting("ui.desk.dir", "")
  }

  func setBaseDir(dir: String): Unit {
    st.putSetting("ui.desk.dir", dir)
  }

  func baseReady(): Bool {
    let b = baseDir()
    return !b.isEmpty() && isDirPath(b)
  }

  func sweep(): SweepResult {
    let r = SweepResult()
    let base = baseDir()
    if (base.isEmpty()) {
      r.failed.add("尚未指定托管目录")
      return r
    }
    ensureDir(base)
    let desk = desktopDir()
    if (desk.isEmpty() || !isDirPath(desk)) {
      r.failed.add("找不到桌面目录")
      return r
    }
    let baseLower = lowerAscii(base)
    let moves = ArrayList<DeskMove>()
    for (it in listDirectory(desk)) {
      if (skipDeskName(it.name, it.hidden)) {
        continue
      }
      let src = pathJoin(desk, it.name)
      if (lowerAscii(src).startsWith(baseLower)) {
        continue
      }
      let dst = pathJoin(base, uniqueName(base, it.name))
      if (movePath(src, dst)) {
        r.moved++
        let m = DeskMove()
        m.src = src
        m.dst = dst
        moves.add(m)
      } else {
        r.failed.add(it.name + " — 移动失败（可能被占用）")
      }
    }
    recordMoves(moves)
    return r
  }

  func moveToBase(paths: ArrayList<String>): Int64 {
    let base = baseDir()
    if (base.isEmpty()) {
      return 0
    }
    ensureDir(base)
    var moved: Int64 = 0
    let moves = ArrayList<DeskMove>()
    for (p in paths) {
      if (skipDeskName(fileNameOf(p), false) || !pathExists(p)) {
        continue
      }
      // 本来就在托管目录里的文件无需再搬（否则会被改名成 xxx (1)）
      if (sameText(dirNameOf(p), base)) {
        moved++
        continue
      }
      let dst = pathJoin(base, uniqueName(base, fileNameOf(p)))
      if (movePath(p, dst)) {
        moved++
        let m = DeskMove()
        m.src = p
        m.dst = dst
        moves.add(m)
      }
    }
    recordMoves(moves)
    return moved
  }

  /** 一次收纳 = 一个批次，可按批次撤销；空批次不落库 */
  func recordMoves(moves: ArrayList<DeskMove>): Unit {
    if (moves.isEmpty()) {
      return
    }
    let batch = st.deskBatchCreate()
    for (m in moves) {
      st.deskMoveAdd(batch, m.src, m.dst)
    }
  }

  func lastBatch(): DeskBatchInfo {
    return st.deskLastBatch()
  }

  /** 把最近一批收纳的文件移回原位置；已被移动/删除或原位置有同名项时跳过 */
  func undoLast(): UndoResult {
    let r = UndoResult()
    let info = st.deskLastBatch()
    if (info.id == 0) {
      return r
    }
    r.had = true
    r.total = info.count
    r.timeText = info.timeText
    let moves = st.deskBatchMoves(info.id)
    var i = Int64(moves.size) - 1
    while (i >= 0) {
      let m = moves[i]
      let name = fileNameOf(m.dst)
      if (!pathExists(m.dst)) {
        r.failed.add(name + " — 已不在托管目录")
      } else if (pathExists(m.src)) {
        r.failed.add(name + " — 原位置已有同名项")
      } else if (movePath(m.dst, m.src)) {
        r.restored++
      } else {
        r.failed.add(name + " — 移回失败")
      }
      i--
    }
    st.deskBatchRemove(info.id)
    return r
  }

  /* ---- 自定义分类 ---- */

  func extraGroups(): ArrayList<String> {
    let out = ArrayList<String>()
    for (n in splitText(st.setting("ui.desk.groups.extra", ""), r'|')) {
      let v = n.trimAscii()
      if (v.isEmpty()) {
        continue
      }
      var dup = false
      for (e in out) {
        if (e == v) {
          dup = true
        }
      }
      if (!dup) {
        out.add(v)
      }
    }
    return out
  }

  /** 内置分类在前，自定义分类按创建顺序在后 */
  func allGroups(): ArrayList<String> {
    let out = ArrayList<String>()
    for (g in DESK_GROUPS) {
      out.add(g)
    }
    for (g in extraGroups()) {
      var dup = false
      for (b in DESK_GROUPS) {
        if (b == g) {
          dup = true
        }
      }
      if (!dup) {
        out.add(g)
      }
    }
    return out
  }

  func isCustomGroup(name: String): Bool {
    for (g in DESK_GROUPS) {
      if (g == name) {
        return false
      }
    }
    return true
  }

  func saveExtraGroups(list: ArrayList<String>): Unit {
    var spec = ""
    for (n in list) {
      if (!spec.isEmpty()) {
        spec += "|"
      }
      spec += n
    }
    if (spec.isEmpty()) {
      st.delSetting("ui.desk.groups.extra")
    } else {
      st.putSetting("ui.desk.groups.extra", spec)
    }
  }

  func validateGroupName(name: String, self: String): String {
    let v = name.trimAscii()
    if (v.isEmpty()) {
      return "名称不能为空"
    }
    if (v.toRuneArray().size > 12) {
      return "名称过长（最多 12 个字符）"
    }
    if (quickContains(v, "|")) {
      return "名称不能包含 | 字符"
    }
    let lv = lowerAscii(v)
    for (g in allGroups()) {
      if (g == self) {
        continue
      }
      if (lowerAscii(g) == lv) {
        return "分类“${v}”已存在"
      }
    }
    return ""
  }

  func addGroup(name: String): String {
    let v = name.trimAscii()
    let err = validateGroupName(v, "")
    if (!err.isEmpty()) {
      return err
    }
    let list = extraGroups()
    list.add(v)
    saveExtraGroups(list)
    return ""
  }

  func renameGroup(oldName: String, newName: String): String {
    if (!isCustomGroup(oldName)) {
      return "内置分类不能重命名"
    }
    let v = newName.trimAscii()
    if (v == oldName) {
      return ""
    }
    let err = validateGroupName(v, oldName)
    if (!err.isEmpty()) {
      return err
    }
    let fin = ArrayList<String>()
    for (g in extraGroups()) {
      fin.add(if (g == oldName) { v } else { g })
    }
    saveExtraGroups(fin)
    let assign = st.setting(assignKey(oldName), "")
    if (!assign.isEmpty()) {
      st.putSetting(assignKey(v), assign)
      st.delSetting(assignKey(oldName))
    }
    let view = st.setting("ui.desk.view." + oldName, "")
    if (!view.isEmpty()) {
      st.putSetting("ui.desk.view." + v, view)
      st.delSetting("ui.desk.view." + oldName)
    }
    let order = st.setting("ui.desk.order." + oldName, "")
    if (!order.isEmpty()) {
      st.putSetting("ui.desk.order." + v, order)
      st.delSetting("ui.desk.order." + oldName)
    }
    let spec = st.setting("ui.desk.tab.order", "")
    if (!spec.isEmpty()) {
      var out = ""
      for (n in splitText(spec, r'|')) {
        if (n.isEmpty()) {
          continue
        }
        if (!out.isEmpty()) {
          out += "|"
        }
        out += if (n == oldName) { v } else { n }
      }
      st.putSetting("ui.desk.tab.order", out)
    }
    let rules = loadRules()
    var changed = false
    for (r in rules) {
      if (r.group == oldName) {
        r.group = v
        changed = true
      }
    }
    if (changed) {
      saveRules(rules)
    }
    return ""
  }

  /** 只删分类不删文件；其中的条目按扩展名回落默认分类 */
  func removeGroup(name: String): String {
    if (!isCustomGroup(name)) {
      return "内置分类不能删除"
    }
    let fin = ArrayList<String>()
    for (g in extraGroups()) {
      if (g != name) {
        fin.add(g)
      }
    }
    saveExtraGroups(fin)
    st.delSetting(assignKey(name))
    st.delSetting("ui.desk.view." + name)
    st.delSetting("ui.desk.order." + name)
    let spec = st.setting("ui.desk.tab.order", "")
    if (!spec.isEmpty()) {
      var out = ""
      for (n in splitText(spec, r'|')) {
        if (n.isEmpty() || n == name) {
          continue
        }
        if (!out.isEmpty()) {
          out += "|"
        }
        out += n
      }
      st.putSetting("ui.desk.tab.order", out)
    }
    let rules = loadRules()
    let keep = ArrayList<DeskRule>()
    for (r in rules) {
      if (r.group != name) {
        keep.add(r)
      }
    }
    if (keep.size != rules.size) {
      saveRules(keep)
    }
    return ""
  }

  /* ---- 手动归属（文件名 -> 分类） ---- */

  func assignKey(group: String): String {
    return "ui.desk.assign." + group
  }

  func loadAssign(): HashMap<String, String> {
    let m = HashMap<String, String>()
    for (g in allGroups()) {
      let spec = st.setting(assignKey(g), "")
      if (spec.isEmpty()) {
        continue
      }
      for (n in splitText(spec, r'|')) {
        if (!n.isEmpty()) {
          m[n] = g
        }
      }
    }
    return m
  }

  func sortNames(list: ArrayList<String>): Unit {
    var i = 1
    while (i < list.size) {
      let cur = list[i]
      var j = i - 1
      while (j >= 0 && lessText(cur, list[j])) {
        list[j + 1] = list[j]
        j--
      }
      list[j + 1] = cur
      i++
    }
  }

  func saveAssign(m: HashMap<String, String>): Unit {
    for (g in allGroups()) {
      let names = ArrayList<String>()
      for ((n, grp) in m) {
        if (grp == g) {
          names.add(n)
        }
      }
      sortNames(names)
      var spec = ""
      for (n in names) {
        if (!spec.isEmpty()) {
          spec += "|"
        }
        spec += n
      }
      if (st.setting(assignKey(g), "") != spec) {
        if (spec.isEmpty()) {
          st.delSetting(assignKey(g))
        } else {
          st.putSetting(assignKey(g), spec)
        }
      }
    }
  }

  /** 把条目手动归入分类；归入其扩展名默认分类时清除手动记录 */
  func assignEntry(name: String, target: String): String {
    if (name.isEmpty() || target.isEmpty()) {
      return ""
    }
    var ok = false
    for (g in allGroups()) {
      if (g == target) {
        ok = true
      }
    }
    if (!ok) {
      return "分类不存在"
    }
    let base = baseDir()
    let defGroup = if (isDirPath(pathJoin(base, name))) { "文件夹" } else { groupOfName(name) }
    let m = loadAssign()
    if (target == defGroup) {
      if (m.contains(name)) {
        m.remove(name)
      }
    } else {
      m[name] = target
    }
    saveAssign(m)
    return ""
  }

  /** 条目真实改名后迁移手动归属：旧名从各分类移除，新名按原分类写回（等于新默认分类则不写） */
  func migrateAssign(oldName: String, newName: String, group: String): Unit {
    if (oldName.isEmpty() || newName.isEmpty() || oldName == newName) {
      return
    }
    let m = loadAssign()
    if (!m.contains(oldName)) {
      return
    }
    m.remove(oldName)
    let base = baseDir()
    let defGroup = if (isDirPath(pathJoin(base, newName))) { "文件夹" } else { groupOfName(newName) }
    if (group != defGroup) {
      m[newName] = group
    }
    saveAssign(m)
  }

  /* ---- 收纳规则（自动归类） ---- */

  func loadRules(): ArrayList<DeskRule> {
    let out = ArrayList<DeskRule>()
    let spec = st.setting("ui.desk.rules", "")
    if (spec.isEmpty()) {
      return out
    }
    for (line in splitText(spec, r'\n')) {
      if (line.isEmpty()) {
        continue
      }
      let f = splitText(line, r'\t')
      if (f.size < 4) {
        continue
      }
      let r = DeskRule()
      r.enabled = f[0] == "1"
      r.kind = f[1]
      r.pattern = f[2]
      r.group = f[3]
      if ((r.kind == "EXT" || r.kind == "NAME") && !r.pattern.isEmpty() && !r.group.isEmpty()) {
        out.add(r)
      }
    }
    return out
  }

  func saveRules(list: ArrayList<DeskRule>): Unit {
    var spec = ""
    for (r in list) {
      if (!spec.isEmpty()) {
        spec += "\n"
      }
      spec += (if (r.enabled) { "1" } else { "0" }) + "\t" + r.kind + "\t" + r.pattern + "\t" + r.group
    }
    if (spec.isEmpty()) {
      st.delSetting("ui.desk.rules")
    } else {
      st.putSetting("ui.desk.rules", spec)
    }
  }

  /** 从前到后找第一条启用且目标分类仍存在的规则；目标分类被删的规则直接跳过 */
  func ruleTargetFor(rules: ArrayList<DeskRule>, name: String, isDir: Bool, names: ArrayList<String>): String {
    for (r in rules) {
      if (!r.enabled) {
        continue
      }
      var exists = false
      for (n in names) {
        if (n == r.group) {
          exists = true
        }
      }
      if (!exists) {
        continue
      }
      if (ruleMatches(r, name, isDir)) {
        return r.group
      }
    }
    return ""
  }

  func grouped(): ArrayList<DeskGroup> {
    let out = ArrayList<DeskGroup>()
    let names = allGroups()
    let map = HashMap<String, ArrayList<DeskEntry>>()
    for (g in names) {
      map[g] = ArrayList<DeskEntry>()
    }
    let assign = loadAssign()
    let rules = loadRules()
    let base = baseDir()
    if (!base.isEmpty() && isDirPath(base)) {
      for (it in listDirectory(base)) {
        if (skipDeskName(it.name, it.hidden)) {
          continue
        }
        let e = DeskEntry()
        e.path = pathJoin(base, it.name)
        e.name = it.name
        e.directory = it.isDir
        var g = if (it.isDir) { "文件夹" } else { groupOfName(it.name) }
        var manual = false
        if (assign.contains(it.name)) {
          let ag = assign[it.name]
          var exists = false
          for (n in names) {
            if (n == ag) {
              exists = true
            }
          }
          if (exists) {
            g = ag
            manual = true
          }
        }
        // 手动归类优先；未被手动指定时按规则顺序找第一条命中的规则
        if (!manual) {
          let rt = ruleTargetFor(rules, it.name, it.isDir, names)
          if (!rt.isEmpty()) {
            g = rt
          }
        }
        e.group = g
        map[g].add(e)
      }
    }
    for (gName in names) {
      let list = map[gName]
      // 内置分类为空时隐藏；自定义分类为空也保留页签，便于拖入
      if (list.isEmpty() && !isCustomGroup(gName)) {
        continue
      }
      sortEntries(list)
      applyOrder(gName, list)
      let g = DeskGroup()
      g.name = gName
      g.entries = list
      out.add(g)
    }
    applyTabOrder(out)
    return out
  }

  /** 按用户拖拽保存的 tab 顺序重排；未记录的（当前为空）分组按默认顺序排在后面 */
  func applyTabOrder(out: ArrayList<DeskGroup>): Unit {
    let spec = st.setting("ui.desk.tab.order", "")
    if (spec.isEmpty()) {
      return
    }
    let byName = HashMap<String, DeskGroup>()
    for (g in out) {
      byName[g.name] = g
    }
    let fin = ArrayList<DeskGroup>()
    let seen = HashSet<String>()
    for (p in splitText(spec, r'|')) {
      if (p.isEmpty() || seen.contains(p)) {
        continue
      }
      if (byName.contains(p)) {
        fin.add(byName[p])
        seen.add(p)
      }
    }
    for (g in out) {
      if (!seen.contains(g.name)) {
        fin.add(g)
      }
    }
    out.clear()
    for (g in fin) {
      out.add(g)
    }
  }

  func saveTabOrder(names: ArrayList<String>): Unit {
    var spec = ""
    var first = true
    for (n in names) {
      if (!first) {
        spec += "|"
      }
      spec += n
      first = false
    }
    st.putSetting("ui.desk.tab.order", spec)
  }

  func sortEntries(list: ArrayList<DeskEntry>): Unit {
    var i = 1
    while (i < list.size) {
      let cur = list[i]
      var j = i - 1
      while (j >= 0 && lessText(cur.name, list[j].name)) {
        list[j + 1] = list[j]
        j--
      }
      list[j + 1] = cur
      i++
    }
  }

  func orderSpec(group: String): String {
    return st.setting("ui.desk.order." + group, "")
  }

  func applyOrder(group: String, entries: ArrayList<DeskEntry>): Unit {
    let spec = orderSpec(group)
    if (spec.isEmpty()) {
      return
    }
    let byName = HashMap<String, DeskEntry>()
    for (e in entries) {
      byName[e.name] = e
    }
    let ordered = ArrayList<DeskEntry>()
    for (name in splitText(spec, r'|')) {
      if (name.isEmpty()) {
        continue
      }
      if (byName.contains(name)) {
        ordered.add(byName[name])
        byName.remove(name)
      }
    }
    for (e in entries) {
      if (byName.contains(e.name)) {
        ordered.add(e)
      }
    }
    entries.clear()
    for (e in ordered) {
      entries.add(e)
    }
  }

  func saveOrder(group: String, names: ArrayList<String>): Unit {
    var spec = ""
    var first = true
    for (n in names) {
      if (!first) {
        spec += "|"
      }
      spec += n
      first = false
    }
    st.putSetting("ui.desk.order." + group, spec)
  }

  func rename(entry: DeskEntry, newName: String): String {
    let nn = newName.trimAscii()
    if (nn.isEmpty()) {
      return "名称不能为空"
    }
    let dst = pathJoin(dirNameOf(entry.path), nn)
    if (sameText(dst, entry.path)) {
      return ""
    }
    if (pathExists(dst)) {
      return "同名文件已存在: ${nn}"
    }
    let a = toWide(entry.path)
    let b = toWide(dst)
    let ok = unsafe { MoveFileW(a, b) }
    freeWide(a)
    freeWide(b)
    if (ok == 0) {
      return "重命名失败，文件可能被占用"
    }
    return ""
  }
}