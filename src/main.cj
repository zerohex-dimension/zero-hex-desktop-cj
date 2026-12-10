package zhex

import std.collection.*

const TRAY_CALLBACK: UInt32 = 0x8001
const TRAY_ID: UInt32 = 1

func writeWideTo(buf: CPointer<UInt8>, byteOff: Int64, s: String, maxChars: Int64): Unit {
  let w = toWide(s)
  let n = wideLen(w)
  var i: Int64 = 0
  while (i < n && i < maxChars - 1) {
    unsafe { CPointer<UInt16>(buf).write(byteOff / 2 + i, unsafe { w.read(i) }) }
    i++
  }
  unsafe { CPointer<UInt16>(buf).write(byteOff / 2 + i, UInt16(0)) }
  freeWide(w)
}

class TrayHost <: AppWindow {
  var qb: QuickBar
  var desk: DeskWindow
  var settings: SettingsWindow
  var clip: ClipService
  var clipPanel: ClipPanel
  var st: Storage
  var icon: CPointer<Unit> = CPointer<Unit>()
  var added: Bool = false
  var hotOn1: Bool = false
  var hotOn2: Bool = false
  var customHk: ArrayList<AppHotkey> = ArrayList<AppHotkey>()
  var taskbarMsg: UInt32 = 0

  init(qb: QuickBar, desk: DeskWindow, settings: SettingsWindow, clip: ClipService, clipPanel: ClipPanel, st: Storage) {
    super()
    this.qb = qb
    this.desk = desk
    this.settings = settings
    this.clip = clip
    this.clipPanel = clipPanel
    this.st = st
  }

  func install(): Bool {
    if (!create("ZHexTrayHost", "ZeroHexTray", EX_TOOLWINDOW, 0, 0, 1, 1)) {
      return false
    }
    icon = makeTrayIcon()
    if (icon.isNull()) {
      icon = appIcon()
    }
    let wm = toWide("TaskbarCreated")
    taskbarMsg = unsafe { RegisterWindowMessageW(wm) }
    freeWide(wm)
    addIcon()
    let listenerOk = unsafe { AddClipboardFormatListener(hwnd) } != 0
    logLine("tray install iconNull=${icon.isNull()} added=${added} clipListener=${listenerOk}")
    return true
  }

  func addIcon(): Unit {
    if (added || icon.isNull()) {
      return
    }
    let buf = zeroBuf(512)
    putU32(buf, 0, 296) // cbSize
    putPtr(buf, 1, hwnd)
    putU32(buf, 4, TRAY_ID)
    putU32(buf, 5, 0x07) // NIF_MESSAGE|NIF_ICON|NIF_TIP
    putU32(buf, 6, TRAY_CALLBACK)
    putPtr(buf, 4, icon)
    writeWideTo(buf, 40, "零进制 快捷桌面", 128)
    let ok = unsafe { Shell_NotifyIconW(0, buf) }
    freeBuf(buf)
    added = ok != 0
    if (!added) {
      logLine("Shell_NotifyIcon NIM_ADD failed err=${unsafe { GetLastError() }}")
    }
  }

  func removeIcon(): Unit {
    if (!added) {
      return
    }
    let buf = zeroBuf(64)
    putU32(buf, 0, 296)
    putPtr(buf, 1, hwnd)
    putU32(buf, 4, TRAY_ID)
    unsafe { Shell_NotifyIconW(2, buf) }
    freeBuf(buf)
    added = false
  }

  func bindHotkey(hkId: Int32, spec: String): Unit {
    if (hkId == 1) {
      hotOn1 = false
    } else if (hkId == 2) {
      hotOn2 = false
    }
    unsafe { UnregisterHotKey(hwnd, hkId) }
    let hk = parseHotkey(spec)
    if (hk < 0) {
      logLine("hotkey parse failed: ${spec}")
      return
    }
    let mods = UInt32((hk >> 32) & 0xFF)
    let vk = UInt32(hk & 0xFFFF)
    let ok = unsafe { RegisterHotKey(hwnd, hkId, mods, vk) } != 0
    if (hkId == 1) {
      hotOn1 = ok
    } else if (hkId == 2) {
      hotOn2 = ok
    }
    if (!ok) {
      logLine("RegisterHotKey failed: ${spec} err=${unsafe { GetLastError() }}")
    } else {
      logLine("hotkey registered: id=${hkId} ${spec}")
    }
  }

  public override func onHotkey(id: Int32): Unit {
    if (id == 1) {
      qb.toggle()
    } else if (id == 2) {
      if (clip.enabled()) {
        clipPanel.toggleAtCursor()
      }
    } else if (id >= 100) {
      let idx = Int64(id - 100)
      if (idx >= 0 && idx < Int64(customHk.size)) {
        let hk = customHk[idx]
        let err = openTarget(hk.target)
        if (!err.isEmpty()) {
          logLine("custom hotkey open failed: ${err}")
          showError("快捷键「${hk.name}」启动失败：\n${hk.target}\n请检查目标是否已被移动或删除。")
        } else {
          logLine("custom hotkey fired: ${hk.spec} -> ${hk.target}")
        }
      }
    }
  }

  /* ---------- 自定义快捷键（id 100 起，按列表顺序注册） ---------- */

  func unregisterCustom(): Unit {
    var i: Int32 = 0
    while (i < Int32(customHk.size)) {
      unsafe { UnregisterHotKey(hwnd, 100 + i) }
      i++
    }
  }

  public func reloadCustomHotkeys(): Unit {
    unregisterCustom()
    customHk = st.hotkeys()
    var i: Int32 = 0
    for (h in customHk) {
      let hk = parseHotkey(h.spec)
      if (hk >= 0) {
        let ok = unsafe {
          RegisterHotKey(hwnd, 100 + i, UInt32((hk >> 32) & 0xFF), UInt32(hk & 0xFFFF))
        } != 0
        if (!ok) {
          logLine("custom hotkey register failed: ${h.spec} (${h.name}) err=${unsafe { GetLastError() }}")
        }
      } else {
        logLine("custom hotkey parse failed: ${h.spec} (${h.name})")
      }
      i++
    }
  }

  /** 打开快捷键管理：管理期间暂停全部热键，关闭后统一重新注册 */
  public func openHotkeyManager(): Unit {
    unsafe { UnregisterHotKey(hwnd, 1) }
    unsafe { UnregisterHotKey(hwnd, 2) }
    unregisterCustom()
    let d = HotkeyDlg(st)
    if (d.createDlg(620, 580)) {
      runDialog(d)
    }
    bindHotkey(1, st.setting("quickbar.hotkey", "CTRL+ALT+H"))
    bindHotkey(2, st.setting("clip.hotkey", "CTRL+ALT+V"))
    reloadCustomHotkeys()
  }

  public override func onAppMessage(m: UInt32, w: UIntNative, l: IntNative): Bool {
    if (m == WM_CLIPBOARDUPDATE) {
      clip.capture()
      return true
    }
    if (taskbarMsg != 0 && m == taskbarMsg) {
      added = false
      addIcon()
      return true
    }
    if (m == TRAY_CALLBACK) {
      let evt = Int32(l & 0xFFFF)
      if (evt == 0x0202 || evt == 0x0205 || evt == 0x0203 || evt == 0x007B) {
        showMenu()
        return true
      }
      return true
    }
    return false
  }

  func showMenu(): Unit {
    let items = ArrayList<MenuItemSpec>()
    items.add(menuSpec(1, "打开设置"))
    items.add(menuSpec(2, "打开快捷界面"))
    let enabled = desk.enabled()
    let label = if (!enabled) {
      "桌面助手（未启用）"
    } else if (desk.visible) {
      "临时隐藏桌面助手"
    } else {
      "临时显示桌面助手"
    }
    items.add(menuSpec(3, label))
    items.add(menuSpec(5, "剪贴板历史"))
    items.add(menuSpec(7, "快捷键管理"))
    items.add(menuSep())
    items.add(menuSpec(6, "关于 ${APP_TITLE}"))
    items.add(menuSpec(4, "退出系统"))
    var sp = POINT2()
    unsafe { GetCursorPos(inout sp) }
    let cmd = popupMenu(hwnd, items, sp.x, sp.y)
    if (cmd == 1) {
      settings.showWindow(0)
    } else if (cmd == 2) {
      qb.toggle()
    } else if (cmd == 3) {
      if (!enabled) {
        settings.showWindow(2)
      } else if (desk.visible) {
        desk.hidePanel()
      } else {
        desk.showPanel()
      }
    } else if (cmd == 5) {
      clipPanel.toggleAtCursor()
    } else if (cmd == 7) {
      openHotkeyManager()
    } else if (cmd == 6) {
      showAbout()
    } else if (cmd == 4) {
      shutdown()
    }
  }

  func shutdown(): Unit {
    logLine("tray exit requested")
    if (hotOn1) {
      unsafe { UnregisterHotKey(hwnd, 1) }
      hotOn1 = false
    }
    if (hotOn2) {
      unsafe { UnregisterHotKey(hwnd, 2) }
      hotOn2 = false
    }
    removeIcon()
    unsafe { PostQuitMessage(0) }
  }

  public override func onDestroy(): Unit {
    if (hotOn1) {
      unsafe { UnregisterHotKey(hwnd, 1) }
      hotOn1 = false
    }
    if (hotOn2) {
      unsafe { UnregisterHotKey(hwnd, 2) }
      hotOn2 = false
    }
    unregisterCustom()
    unsafe { RemoveClipboardFormatListener(hwnd) }
    if (!icon.isNull()) {
      unsafe { DestroyIcon(icon) }
      icon = CPointer<Unit>()
    }
  }
}

class SettingsOpenerAdapter <: SettingsOpener {
  var s: SettingsWindow
  var tab: Int32
  init(s: SettingsWindow, tab: Int32) {
    this.s = s
    this.tab = tab
  }
  public func openSettings(): Unit {
    s.showWindow(tab)
  }
}

class AppHooks <: SettingsHooks {
  var qb: QuickBar
  var desk: DeskWindow
  var tray: TrayHost
  var settings: SettingsWindow
  var clipPanel: ClipPanel

  init(qb: QuickBar, desk: DeskWindow, tray: TrayHost, settings: SettingsWindow, clipPanel: ClipPanel) {
    this.qb = qb
    this.desk = desk
    this.tray = tray
    this.settings = settings
    this.clipPanel = clipPanel
  }

  public func applyTheme(name: String): Unit {
    setTheme(name)
    if (!settings.hwnd.isNull()) {
      settings.repaint()
    }
    if (!qb.hwnd.isNull()) {
      qb.repaint()
    }
    if (!desk.hwnd.isNull()) {
      desk.repaint()
    }
    if (!clipPanel.hwnd.isNull()) {
      clipPanel.repaint()
    }
  }

  public func applyBackgroundImage(path: String): Unit {
    setBackgroundImage(path)
    if (!settings.hwnd.isNull()) {
      settings.repaint()
    }
    if (!qb.hwnd.isNull()) {
      qb.repaint()
    }
    if (!desk.hwnd.isNull()) {
      desk.repaint()
    }
    if (!clipPanel.hwnd.isNull()) {
      clipPanel.repaint()
    }
  }

  public func manageHotkeys(): Unit {
    tray.openHotkeyManager()
  }

  public func previewBarAlpha(a: Float64): Unit {
    qb.previewAlpha(a)
  }
  public func resetBarGeometry(): Unit {
    qb.resetGeometry()
  }
  public func applyQuickbarEnabled(on: Bool): Unit {
    if (!on) {
      qb.hideBar()
    }
  }
  public func applyHotkey(spec: String): Unit {
    tray.bindHotkey(1, spec)
  }
  public func applyClipHotkey(spec: String): Unit {
    tray.bindHotkey(2, spec)
  }
  public func previewDeskAlpha(a: Float64): Unit {
    desk.previewAlpha(a)
  }
  public func deskSetSingleClick(v: Bool): Unit {
    desk.setSingleClick(v)
  }
  public func deskApplyEnabled(on: Bool): Unit {
    if (on) {
      if (desk.enabled()) {
        desk.showPanel()
      }
    } else {
      desk.hidePanel()
    }
  }
  public func deskRefresh(): Unit {
    desk.refresh()
  }
}

main(args: Array<String>): Int64 {
  unsafe { SetProcessDpiAwarenessContext(IntNative(-4)) }
  let dpi = unsafe { GetDpiForSystem() }
  UI_SCALE = Float32(dpi) / 96.0
  unsafe { CoInitializeEx(CPointer<Unit>(), 2) }
  if (!initGdiplus()) {
    return 1
  }
  if (!acquireSingleInstance()) {
    return 0
  }
  initLog(pathJoin(appDataDir(), "zero-hex.log"))
  logLine("==== boot scale=${UI_SCALE} ====")
  let st = Storage(dbFilePath())
  if (!st.db.ok()) {
    return 1
  }
  setTheme(st.setting("ui.theme", "black"))
  setBackgroundImage(st.setting("ui.bg.image", ""))
  healLnkShortcuts(st)
  let deskSvc = DeskService(st)
  let qb = QuickBar(st)
  let desk = DeskWindow(st, deskSvc)
  let settings = SettingsWindow(st, deskSvc)
  let clipSvc = ClipService(st)
  let clipPanel = ClipPanel(st, clipSvc)
  let tray = TrayHost(qb, desk, settings, clipSvc, clipPanel, st)
  if (!tray.install()) {
    logLine("tray host create failed")
  }
  qb.opener = SettingsOpenerAdapter(settings, 1)
  desk.opener = SettingsOpenerAdapter(settings, 2)
  settings.hooks = AppHooks(qb, desk, tray, settings, clipPanel)

  // “启动时隐藏快捷界面”：任何方式启动都生效，不只是开机自启
  var hidden = st.setting("autostart.hidden", "false") == "true"
  for (a in args) {
    if (a == "--hidden") {
      hidden = true
    }
  }
  if (!hidden) {
    qb.showBar()
  }
  // 只隐藏快捷界面；桌面助手是常驻桌面组件，启用时照常显示
  if (deskSvc.enabled()) {
    desk.showPanel()
  }
  tray.bindHotkey(1, st.setting("quickbar.hotkey", "CTRL+ALT+H"))
  tray.bindHotkey(2, st.setting("clip.hotkey", "CTRL+ALT+V"))
  tray.reloadCustomHotkeys()
  logLine("ready hidden=${hidden} hotkey=${st.setting("quickbar.hotkey", "CTRL+ALT+H")} clip=${st.setting("clip.hotkey", "CTRL+ALT+V")} custom=${st.hotkeys().size}")

  var msg = MSG()
  while (true) {
    let r = unsafe { GetMessageW(inout msg, CPointer<Unit>(), 0, 0) }
    if (r <= 0) {
      break
    }
    unsafe {
      TranslateMessage(inout msg)
      DispatchMessageW(inout msg)
    }
  }
  return 0
}