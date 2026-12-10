package zhex

import std.collection.*

foreign {
  func BitBlt(dst: CPointer<Unit>, x: Int32, y: Int32, w: Int32, h: Int32, src: CPointer<Unit>, sx: Int32, sy: Int32, rop: UInt32): Int32
}

var CLASSES: HashMap<String, Bool> = HashMap<String, Bool>()
var WINDOWS: HashMap<IntNative, AppWindow> = HashMap<IntNative, AppWindow>()
var NEXT_WID: IntNative = 1
var PROP_WID: CPointer<UInt16> = CPointer<UInt16>()
var MAIN_WINDOW: CPointer<Unit> = CPointer<Unit>()
var UI_SCALE: Float32 = 1.0
var APP_QUIT: Bool = false

class MenuItemSpec {
  var id: Int32 = 0
  var label: String = ""
  var checked: Bool = false
  var disabled: Bool = false
  var separator: Bool = false
  var children: ArrayList<MenuItemSpec> = ArrayList<MenuItemSpec>()

  init() {}

  init(id: Int32, label: String) {
    this.id = id
    this.label = label
  }
}

func menuSpec(id: Int32, label: String): MenuItemSpec {
  return MenuItemSpec(id, label)
}

func menuSep(): MenuItemSpec {
  let s = MenuItemSpec()
  s.separator = true
  return s
}

func addMenuItem(parent: CPointer<Unit>, spec: MenuItemSpec): Unit {
  var mi = MENUITEMINFO()
  mi.cbSize = UInt32(80)
  if (spec.separator) {
    mi.fMask = MIIM_FTYPE
    mi.fType = MFT_SEPARATOR
    unsafe { InsertMenuItemW(parent, 0xFFFFFFFF, 1, inout mi) }
    return
  }
  mi.fMask = MIIM_ID | MIIM_STRING | MIIM_FTYPE | MIIM_STATE
  mi.wID = UInt32(spec.id)
  var state: UInt32 = 0
  if (spec.checked) {
    state |= MFS_CHECKED
  }
  if (spec.disabled) {
    state |= MFS_GRAYED
  }
  mi.fState = state
  if (!spec.children.isEmpty()) {
    let sub = unsafe { CreatePopupMenu() }
    for (c in spec.children) {
      addMenuItem(sub, c)
    }
    mi.fMask |= MIIM_SUBMENU
    mi.hSubMenu = sub
  }
  let wtxt = toWide(spec.label)
  mi.dwTypeData = wtxt
  mi.cch = UInt32(wideLen(wtxt) + 1)
  unsafe { InsertMenuItemW(parent, 0xFFFFFFFF, 1, inout mi) }
  freeWide(wtxt)
}

/** 弹出原生菜单，返回命令 id；选中项未知时返回 0 */
func popupMenu(owner: CPointer<Unit>, items: ArrayList<MenuItemSpec>, sx: Int32, sy: Int32): Int32 {
  let menu = unsafe { CreatePopupMenu() }
  for (it in items) {
    addMenuItem(menu, it)
  }
  unsafe { SetForegroundWindow(owner) }
  let cmd = unsafe { TrackPopupMenuEx(menu, TPM_RETURNCMD | TPM_RIGHTBUTTON, sx, sy, owner, CPointer<Unit>()) }
  unsafe { DestroyMenu(menu) }
  unsafe { PostMessageW(owner, 0x0000, 0, 0) }
  return cmd
}

/* ==================== 窗口基类 ==================== */

@C
func globalWndProc(h: CPointer<Unit>, m: UInt32, w: UIntNative, l: IntNative): IntNative {
  if (PROP_WID.isNull()) {
    return unsafe { DefWindowProcW(h, m, w, l) }
  }
  let id = IntNative(unsafe { GetPropW(h, PROP_WID) })
  if (WINDOWS.contains(id)) {
    return WINDOWS[id].handleMessage(m, w, l)
  }
  return unsafe { DefWindowProcW(h, m, w, l) }
}

open class AppWindow {
  var hwnd: CPointer<Unit> = CPointer<Unit>()
  var wid: IntNative = 0
  var x: Int32 = 0
  var y: Int32 = 0
  var w: Int32 = 0
  var h: Int32 = 0
  var scale: Float32 = 1.0
  var layered: Bool = true
  var result: IntNative = 0
  var currentCursor: UIntNative = IDC_ARROW
  var lastMouseX: Int32 = 0
  var lastMouseY: Int32 = 0
  var pressed: Bool = false
  var destroyed: Bool = false

  init() {}

  func create(cls: String, title: String, ex: UInt32, x: Int32, y: Int32, w: Int32, h: Int32): Bool {
    this.x = x
    this.y = y
    this.w = w
    this.h = h
    this.scale = UI_SCALE
    this.destroyed = false
    let wcName = toWide(cls)
    if (!CLASSES.contains(cls)) {
      var wc = WNDCLASSEXW()
      wc.cbSize = UInt32(80)
      wc.style = 0x0002 | 0x0001 | 0x0008
      wc.lpfnWndProc = CPointer<Unit>(globalWndProc)
      wc.hInstance = unsafe { GetModuleHandleW(CPointer<UInt16>()) }
      wc.lpszClassName = wcName
      wc.hCursor = unsafe { LoadCursorW(CPointer<Unit>(), IDC_ARROW) }
      unsafe { RegisterClassExW(inout wc) }
      CLASSES[cls] = true
    }
    let titleW = toWide(title)
    let style = WS_POPUP | WS_CLIPCHILDREN
    let hw = unsafe {
      CreateWindowExW(ex, wcName, titleW, style,
        Int32(Float32(x) * scale), Int32(Float32(y) * scale),
        Int32(Float32(w) * scale), Int32(Float32(h) * scale),
        CPointer<Unit>(), CPointer<Unit>(), unsafe { GetModuleHandleW(CPointer<UInt16>()) }, CPointer<Unit>())
    }
    freeWide(wcName)
    freeWide(titleW)
    if (hw.isNull()) {
      logLine("CreateWindowExW failed cls=${cls} err=${unsafe { GetLastError() }}")
      return false
    }
    this.hwnd = hw
    this.wid = NEXT_WID
    NEXT_WID++
    if (PROP_WID.isNull()) {
      PROP_WID = toWide("zhexWid")
    }
    unsafe { SetPropW(hw, PROP_WID, UIntNative(wid)) }
    WINDOWS[wid] = this
    unsafe { DragAcceptFiles(hwnd, 1) }
    return true
  }

  func handleMessage(m: UInt32, w: UIntNative, l: IntNative): IntNative {
    result = 0
    if (m == WM_DESTROY) {
      destroyed = true
      if (WINDOWS.contains(wid)) {
        WINDOWS.remove(wid)
      }
      onDestroy()
      if (WINDOWS.isEmpty()) {
        unsafe { PostQuitMessage(0) }
      }
      return 0
    }
    if (m == WM_CLOSE) {
      unsafe { DestroyWindow(hwnd) }
      return 0
    }
    if (m == WM_ERASEBKGND) {
      return 1
    }
    if (m == WM_PAINT) {
      if (!layered) {
        repaint()
      }
      return 0
    }
    if (m == WM_MOUSEMOVE) {
      let cx = logical(loWord(l))
      let cy = logical(hiWord(l))
      lastMouseX = cx
      lastMouseY = cy
      onMove(cx, cy)
      return result
    }
    if (m == WM_LBUTTONDOWN) {
      let cx = logical(loWord(l))
      let cy = logical(hiWord(l))
      pressed = true
      unsafe { SetCapture(hwnd) }
      onDown(cx, cy)
      return result
    }
    if (m == WM_LBUTTONUP) {
      let cx = logical(loWord(l))
      let cy = logical(hiWord(l))
      pressed = false
      unsafe { ReleaseCapture() }
      onUp(cx, cy)
      return result
    }
    if (m == WM_LBUTTONDBLCLK) {
      onDoubleClick(logical(loWord(l)), logical(hiWord(l)))
      return result
    }
    if (m == WM_RBUTTONUP) {
      onRightUp(logical(loWord(l)), logical(hiWord(l)))
      return result
    }
    if (m == WM_MOUSEWHEEL) {
      let wp = Int64(w)
      var delta = Int32((wp >> 16) & 0xFFFF)
      if (delta >= 32768) {
        delta -= 65536
      }
      onWheel(delta)
      return result
    }
    if (m == WM_KEYDOWN) {
      onKey(Int32(w))
      return result
    }
    if (m == WM_SYSKEYDOWN) {
      // Alt 组合键走 SYSKEYDOWN；未消费时交回系统（如 Alt+F4）
      if (onSysKey(Int32(w))) {
        return result
      }
      return unsafe { DefWindowProcW(hwnd, m, w, l) }
    }
    if (m == WM_CHAR) {
      onChar(UInt32(w))
      return result
    }
    if (m == WM_IME_STARTCOMPOSITION) {
      onImeStart()
      return 0
    }
    if (m == WM_IME_COMPOSITION) {
      onImeComposition(Int32(l))
      return 0
    }
    if (m == WM_IME_ENDCOMPOSITION) {
      onImeEnd()
      return 0
    }
    if (m == WM_TIMER) {
      onTimer(w)
      return result
    }
    if (m == WM_HOTKEY) {
      onHotkey(Int32(w))
      return result
    }
    if (m == WM_ACTIVATE) {
      if (Int32(w & 0xFFFF) != 0) {
        onActivate()
      } else {
        onDeactivate()
      }
      return result
    }
    if (m == WM_DROPFILES) {
      let paths = ArrayList<String>()
      let count = unsafe { DragQueryFileW(w, 0xFFFFFFFF, CPointer<UInt16>(), 0) }
      var i: UInt32 = 0
      while (i < count) {
        let buf = unsafe { LibC.malloc<UInt16>(count: 4096) }
        unsafe { DragQueryFileW(w, i, buf, 2048) }
        paths.add(fromWide(buf))
        unsafe { LibC.free(buf) }
        i++
      }
      unsafe { DragFinish(w) }
      onDropFiles(paths)
      return 0
    }
    if (onAppMessage(m, w, l)) {
      return result
    }
    if (m == WM_SETCURSOR) {
      unsafe { SetCursor(unsafe { LoadCursorW(CPointer<Unit>(), currentCursor) }) }
      return 1
    }
    return unsafe { DefWindowProcW(hwnd, m, w, l) }
  }

  func loWord(l: IntNative): Int32 {
    let v = Int64(l) & 0xFFFF
    return Int32(v)
  }

  func hiWord(l: IntNative): Int32 {
    let v = (Int64(l) >> 16) & 0xFFFF
    return Int32(v)
  }

  func logical(px: Int32): Int32 {
    return Int32(Float32(px) / scale)
  }

  func repaint(): Unit {
    let p = Painter(w, h, scale)
    onPaint(p)
    if (layered) {
      p.end(hwnd)
    } else {
      p.endBlit(hwnd)
    }
  }

  func setBounds(nx: Int32, ny: Int32, nw: Int32, nh: Int32): Unit {
    x = nx
    y = ny
    w = nw
    h = nh
    unsafe { SetWindowPos(hwnd, HWND_TOP, Int32(Float32(x) * scale), Int32(Float32(y) * scale), Int32(Float32(w) * scale), Int32(Float32(h) * scale), SWP_NOZORDER | SWP_NOACTIVATE) }
    repaint()
  }

  func moveTo(nx: Int32, ny: Int32): Unit {
    x = nx
    y = ny
    unsafe { SetWindowPos(hwnd, HWND_TOP, Int32(Float32(x) * scale), Int32(Float32(y) * scale), 0, 0, SWP_NOSIZE | SWP_NOZORDER | SWP_NOACTIVATE) }
  }

  func show(activate: Bool): Unit {
    let cmd: Int32 = if (activate) { SW_SHOW } else { SW_SHOWNA }
    unsafe { ShowWindow(hwnd, cmd) }
    if (activate) {
      unsafe { SetForegroundWindow(hwnd) }
    }
    repaint()
  }

  func hide(): Unit {
    unsafe { ShowWindow(hwnd, SW_HIDE) }
  }

  func setTopmost(on: Bool): Unit {
    let after: IntNative = if (on) { HWND_TOPMOST } else { HWND_NOTOPMOST }
    unsafe { SetWindowPos(hwnd, after, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE) }
  }

  func toBottom(): Unit {
    unsafe { SetWindowPos(hwnd, HWND_BOTTOM, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE) }
  }

  func cursor(id: UIntNative): Unit {
    if (currentCursor != id) {
      currentCursor = id
      unsafe { SetCursor(unsafe { LoadCursorW(CPointer<Unit>(), id) }) }
    }
  }

  public open func onPaint(p: Painter): Unit {}
  public open func onDown(cx: Int32, cy: Int32): Unit {}
  public open func onUp(cx: Int32, cy: Int32): Unit {}
  public open func onMove(cx: Int32, cy: Int32): Unit {}
  public open func onDoubleClick(cx: Int32, cy: Int32): Unit {}
  public open func onRightUp(cx: Int32, cy: Int32): Unit {}
  public open func onWheel(delta: Int32): Unit {}
  public open func onKey(vk: Int32): Unit {}
  public open func onSysKey(vk: Int32): Bool { return false }
  public open func onChar(ch: UInt32): Unit {}
  public open func onTimer(id: UIntNative): Unit {}
  public open func onHotkey(id: Int32): Unit {}
  public open func onActivate(): Unit {}
  public open func onDeactivate(): Unit {}
  public open func onDestroy(): Unit {}
  public open func onDropFiles(paths: ArrayList<String>): Unit {}
  public open func onImeStart(): Unit {}
  public open func onImeComposition(flags: Int32): Unit {}
  public open func onImeEnd(): Unit {}
  public open func onAppMessage(m: UInt32, w: UIntNative, l: IntNative): Bool { return false }
}

/* ==================== IME 辅助 ==================== */

func imeString(hwnd: CPointer<Unit>, index: Int32): String {
  let himc = unsafe { ImmGetContext(hwnd) }
  if (himc.isNull()) {
    return ""
  }
  let bytes = unsafe { ImmGetCompositionStringW(himc, index, CPointer<UInt8>(), 0) }
  var out = ""
  if (bytes > 0) {
    // 返回的是字节数且不带结尾 NUL：必须清零并留出 2 字节终止符，
    // 否则 fromWide 会读进缓冲区残留内存（表现为提交后多出上次组合的字母）
    let buf = zeroBuf(Int64(bytes) + 2)
    unsafe { ImmGetCompositionStringW(himc, index, buf, bytes) }
    out = fromWide(CPointer<UInt16>(buf))
    freeBuf(buf)
  }
  unsafe { ImmReleaseContext(hwnd, himc) }
  return out
}

/** 把输入法候选框/组合串定位到窗口内 (x, y)（逻辑坐标） */
func imePlace(hwnd: CPointer<Unit>, x: Int32, y: Int32, scale: Float32): Unit {
  let himc = unsafe { ImmGetContext(hwnd) }
  if (himc.isNull()) {
    return
  }
  let px = Int32(Float32(x) * scale)
  let py = Int32(Float32(y) * scale)
  let cf = zeroBuf(64)
  // COMPOSITIONFORM: dwStyle @0, ptCurrentPos(x@4,y@8)
  putU32(cf, 0, CFS_POINT)
  putI32(cf, 1, px)
  putI32(cf, 2, py)
  unsafe { ImmSetCompositionWindow(himc, cf) }

  let cf2 = zeroBuf(64)
  // CANDIDATEFORM: dwIndex @0, dwStyle @4, ptCurrentPos(x@8,y@12)
  putU32(cf2, 1, CFS_CANDIDATEPOS)
  putI32(cf2, 2, px)
  putI32(cf2, 3, py)
  unsafe { ImmSetCandidateWindow(himc, cf2) }
  freeBuf(cf)
  freeBuf(cf2)
  unsafe { ImmReleaseContext(hwnd, himc) }
}

func clipboardText(): String {
  if (unsafe { IsClipboardFormatAvailable(CF_UNICODETEXT) } == 0) {
    return ""
  }
  if (unsafe { OpenClipboard(CPointer<Unit>()) } == 0) {
    return ""
  }
  var out = ""
  let h = unsafe { GetClipboardData(CF_UNICODETEXT) }
  if (!h.isNull()) {
    let p = unsafe { GlobalLock(h) }
    if (!p.isNull()) {
      out = fromWide(CPointer<UInt16>(p))
      unsafe { GlobalUnlock(h) }
    }
  }
  unsafe { CloseClipboard() }
  return out
}

/* ==================== 消息框 ==================== */

func showError(msg: String): Unit {
  let t = toWide(msg)
  let c = toWide("零进制")
  unsafe { MessageBoxW(CPointer<Unit>(), t, c, MB_OK | MB_ICONERROR | MB_TOPMOST) }
  freeWide(t)
  freeWide(c)
}

func confirmBox(msg: String, title: String): Bool {
  let t = toWide(msg)
  let c = toWide(title)
  let r = unsafe { MessageBoxW(CPointer<Unit>(), t, c, MB_YESNO | MB_ICONQUESTION | MB_TOPMOST) }
  freeWide(t)
  freeWide(c)
  return r == IDYES
}

func activeWindow(): CPointer<Unit> {
  if (!MAIN_WINDOW.isNull()) {
    return MAIN_WINDOW
  }
  return CPointer<Unit>()
}