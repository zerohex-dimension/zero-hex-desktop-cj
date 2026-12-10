package zhex

import std.collection.*
import std.convert.*

interface SettingsHooks {
  func previewBarAlpha(a: Float64): Unit
  func resetBarGeometry(): Unit
  func applyQuickbarEnabled(on: Bool): Unit
  func applyHotkey(spec: String): Unit
  func previewDeskAlpha(a: Float64): Unit
  func deskSetSingleClick(v: Bool): Unit
  func deskApplyEnabled(on: Bool): Unit
  func deskRefresh(): Unit
  func applyClipHotkey(spec: String): Unit
  func applyTheme(name: String): Unit
  func applyBackgroundImage(path: String): Unit
  func manageHotkeys(): Unit
}

func themeLabel(name: String): String {
  let n = themeKey(name)
  var i: Int64 = 0
  while (i < THEME_NAMES.size) {
    if (THEME_NAMES[i] == n) {
      return THEME_LABELS[i]
    }
    i++
  }
  return THEME_LABELS[0]
}

class NoopSettingsHooks <: SettingsHooks {
  public func previewBarAlpha(a: Float64): Unit {}
  public func resetBarGeometry(): Unit {}
  public func applyQuickbarEnabled(on: Bool): Unit {}
  public func applyHotkey(spec: String): Unit {}
  public func previewDeskAlpha(a: Float64): Unit {}
  public func deskSetSingleClick(v: Bool): Unit {}
  public func deskApplyEnabled(on: Bool): Unit {}
  public func deskRefresh(): Unit {}
  public func applyClipHotkey(spec: String): Unit {}
  public func applyTheme(name: String): Unit {}
  public func applyBackgroundImage(path: String): Unit {}
  public func manageHotkeys(): Unit {}
}

class SettingsWindow <: AppWindow {
  var st: Storage
  var desk: DeskService
  var hooks: SettingsHooks = NoopSettingsHooks()
  var tab: Int32 = 0
  var created: Bool = false

  var enabledOn: Bool = true
  var hotkey: String = "CTRL+ALT+H"
  var hotkeyFocus: Bool = false
  var hotkeyError: Bool = false
  var autoStartOn: Bool = false
  var autoHiddenOn: Bool = false
  var barAlpha: Float64 = 0.94

  var deskEnabled: Bool = false
  var dirField: Field = Field("")
  var dirFocus: Bool = false
  var deskAlpha: Float64 = 0.78
  var deskSingle: Bool = true
  var deskStatus: String = ""
  var sweeping: Bool = false

  var themeName: String = "black"
  var persistedTheme: String = "black"
  var themeRects: ArrayList<Rect> = ArrayList<Rect>()
  var bgImage: String = ""
  var persistedBgImage: String = ""
  var chooseBgR: Rect = Rect(0, 0, 0, 0)
  var clearBgR: Rect = Rect(0, 0, 0, 0)

  var clipEnabled: Bool = true
  var clipHotkey: String = "CTRL+ALT+V"
  var clipHotkeyFocus: Bool = false
  var clipHotkeyError: Bool = false
  var clipCount: Int64 = 0

  var persistedBarAlpha: Float64 = 0.94
  var persistedDeskAlpha: Float64 = 0.78
  var persistedDir: String = ""
  var persistedDeskEnabled: Bool = false

  var hoverId: Int32 = 0
  var dragSlider: Int32 = 0
  var movingWin: Bool = false
  var dragOffX: Int32 = 0
  var dragOffY: Int32 = 0
  var caretOn: Bool = true
  var lastImeTick: UInt32 = 0

  var closeR: Rect = Rect(0, 0, 0, 0)
  var tab0R: Rect = Rect(0, 0, 0, 0)
  var tab1R: Rect = Rect(0, 0, 0, 0)
  var tab2R: Rect = Rect(0, 0, 0, 0)
  var saveR: Rect = Rect(0, 0, 0, 0)
  var cancelR: Rect = Rect(0, 0, 0, 0)

  var cEnabledR: Rect = Rect(0, 0, 0, 0)
  var hotkeyR: Rect = Rect(0, 0, 0, 0)
  var hotkeyResetR: Rect = Rect(0, 0, 0, 0)
  var manageHotkeyR: Rect = Rect(0, 0, 0, 0)
  var resetGeomR: Rect = Rect(0, 0, 0, 0)
  var barSliderR: Rect = Rect(0, 0, 0, 0)
  var autoStartR: Rect = Rect(0, 0, 0, 0)
  var autoHiddenR: Rect = Rect(0, 0, 0, 0)

  var dEnabledR: Rect = Rect(0, 0, 0, 0)
  var dirR: Rect = Rect(0, 0, 0, 0)
  var browseR: Rect = Rect(0, 0, 0, 0)
  var deskSliderR: Rect = Rect(0, 0, 0, 0)
  var clickR: Rect = Rect(0, 0, 0, 0)
  var sweepR: Rect = Rect(0, 0, 0, 0)
  var refreshR: Rect = Rect(0, 0, 0, 0)
  var rulesR: Rect = Rect(0, 0, 0, 0)
  var undoR: Rect = Rect(0, 0, 0, 0)

  var clipEnabledR: Rect = Rect(0, 0, 0, 0)
  var clipHotkeyR: Rect = Rect(0, 0, 0, 0)
  var clipHotkeyResetR: Rect = Rect(0, 0, 0, 0)
  var clipClearR: Rect = Rect(0, 0, 0, 0)

  init(st: Storage, desk: DeskService) {
    super()
    this.st = st
    this.desk = desk
  }

  func loadValues(): Unit {
    enabledOn = st.setting("quickbar.enabled", "true") != "false"
    hotkey = st.setting("quickbar.hotkey", "CTRL+ALT+H")
    hotkeyError = false
    hotkeyFocus = false
    autoStartOn = st.setting("autostart.enabled", "false") == "true" || autoStartRegistered()
    autoHiddenOn = st.setting("autostart.hidden", "false") == "true"
    persistedBarAlpha = clampF(st.doubleSetting("ui.bar.alpha", 0.94), 0.1, 1.0)
    barAlpha = persistedBarAlpha

    persistedTheme = themeKey(st.setting("ui.theme", "black"))
    themeName = persistedTheme
    persistedBgImage = st.setting("ui.bg.image", "").trimAscii()
    bgImage = persistedBgImage

    persistedDeskEnabled = desk.enabled()
    deskEnabled = persistedDeskEnabled
    persistedDir = desk.baseDir()
    dirField = Field(persistedDir)
    dirFocus = false
    persistedDeskAlpha = clampF(st.doubleSetting("ui.desk.alpha", 0.78), 0.1, 1.0)
    deskAlpha = persistedDeskAlpha
    deskSingle = st.setting("ui.desk.click", "single") != "double"
    deskStatus = if (persistedDir.isEmpty()) { "尚未指定托管目录" } else { "当前托管目录：${persistedDir}" }
    sweeping = false

    clipEnabled = st.setting("clip.enabled", "true") != "false"
    clipHotkey = st.setting("clip.hotkey", "CTRL+ALT+V")
    clipHotkeyFocus = false
    clipHotkeyError = false
    clipCount = st.clipCount()
  }

  func ensureCreated(): Bool {
    if (created && !destroyed) {
      return true
    }
    let wa = workArea()
    let sw = Int32(Float32(wa.right - wa.left) / UI_SCALE)
    let sh = Int32(Float32(wa.bottom - wa.top) / UI_SCALE)
    var px = wa.left + Int32(Float32(sw - 560) * UI_SCALE / 2.0)
    var py = wa.top + Int32(Float32(sh - 668) * UI_SCALE / 2.0)
    if (px < wa.left) { px = wa.left }
    if (py < wa.top) { py = wa.top }
    let ok = create("ZHexSettings", "设置 - 零进制 快捷桌面", EX_LAYERED | EX_TOOLWINDOW | EX_TOPMOST,
      Int32(Float32(px) / UI_SCALE), Int32(Float32(py) / UI_SCALE), 560, 668)
    if (ok) {
      created = true
      unsafe { SetTimer(hwnd, 1, 530, CPointer<Unit>()) }
    }
    return ok
  }

  func showWindow(tabIdx: Int32): Unit {
    loadValues()
    tab = if (tabIdx >= 2) { 2 } else if (tabIdx == 1) { 1 } else { 0 }
    if (!ensureCreated()) {
      return
    }
    show(true)
    unsafe { SetForegroundWindow(hwnd) }
    repaint()
  }

  func closeWindow(): Unit {
    hooks.previewBarAlpha(persistedBarAlpha)
    hooks.previewDeskAlpha(persistedDeskAlpha)
    hooks.applyTheme(persistedTheme)
    hooks.applyBackgroundImage(persistedBgImage)
    hide()
  }

  /* ---------- 绘制 ---------- */

  func labelX(): Int32 {
    return 18
  }

  func fieldX(): Int32 {
    return 132
  }

  func fieldW(): Int32 {
    return w - fieldX() - 18
  }

  public override func onPaint(p: Painter): Unit {
    paintChrome(p, w, h, 10, 40, C_WIN_BG, C_TITLE_BG)
    p.strokeRound(1, 1, w - 2, h - 2, 9, C_WIN_STROKE, 1)
    p.text("设置 - 零进制 快捷桌面", 18, 8, w - 60, 28, 13, C_TITLE_TEXT, true, 0, true)
    closeR = Rect(w - 34, 8, 26, 26)
    if (hoverId == 1) {
      p.fillRound(closeR.x, closeR.y, closeR.w, closeR.h, 4, C_TITLE_HOVER)
    }
    drawClose(p, w - 21, 21, 11, C_TITLE_ICON)

    tab0R = Rect(18, 42, 92, 30)
    tab1R = Rect(18 + 92 + 4, 42, 92, 30)
    tab2R = Rect(18 + (92 + 4) * 2, 42, 92, 30)
    drawTab(p, tab0R, "基础设置", tab == 0, hoverId == 2)
    drawTab(p, tab1R, "快捷界面", tab == 1, hoverId == 3)
    drawTab(p, tab2R, "桌面助手", tab == 2, hoverId == 6)
    p.fillRect(18, 74, w - 36, 1, C_HAIRLINE)

    if (tab == 0) {
      paintBaseTab(p)
    } else if (tab == 1) {
      paintBarTab(p)
    } else {
      paintDeskTab(p)
    }

    p.fillRect(0, h - 56, w, 1, C_HAIRLINE)
    saveR = Rect(w - 18 - 78, h - 46, 78, 30)
    cancelR = Rect(saveR.x - 10 - 78, saveR.y, 78, 30)
    drawButton(p, cancelR.x, cancelR.y, cancelR.w, cancelR.h, "取消", BTN_CARD, hoverId == 5, true)
    drawButton(p, saveR.x, saveR.y, saveR.w, saveR.h, "保存", BTN_PRIMARY, hoverId == 4, true)
  }

  func drawTab(p: Painter, r: Rect, label: String, active: Bool, hover: Bool): Unit {
    if (active) {
      p.fillRound(r.x, r.y, r.w, r.h, 4, C_CARD)
    } else if (hover) {
      p.fillRound(r.x, r.y, r.w, r.h, 4, C_CARD_HOVER)
    }
    p.text(label, r.x, r.y, r.w, r.h, 12, if (active) { C_TEXT } else { C_TEXT2 }, active, 1, true)
  }

  func section(p: Painter, y: Int32, text: String): Unit {
    p.text(text, 18, y, w - 36, 24, 14, C_TEXT, true, 0, true)
  }

  func label(p: Painter, y: Int32, text: String): Unit {
    p.text(text, 18, y, fieldX() - 18 - 10, 30, 12, C_TEXT2, false, 0, true)
  }

  func paintBarTab(p: Painter): Unit {
    section(p, 86, "快捷界面")
    cEnabledR = Rect(18, 120, w - 36, 22)
    drawCheckbox(p, 18, 121, enabledOn, hoverId == 10, "启用快捷界面（关闭后热键与托盘均不再显示）")

    label(p, 154, "显示/隐藏快捷键")
    hotkeyR = Rect(fieldX(), 154, 170, 30)
    drawHotkeyField(p, hotkeyR, hotkey, hotkeyFocus, hotkeyError)
    hotkeyResetR = Rect(hotkeyR.x + hotkeyR.w + 8, 154, 56, 30)
    drawButton(p, hotkeyResetR.x, hotkeyResetR.y, hotkeyResetR.w, hotkeyResetR.h, "重置",
      BTN_CARD, hoverId == 12, true)
    manageHotkeyR = Rect(hotkeyResetR.x + hotkeyResetR.w + 8, 154, 106, 30)
    drawButton(p, manageHotkeyR.x, manageHotkeyR.y, manageHotkeyR.w, manageHotkeyR.h, "快捷键管理…",
      BTN_CARD, hoverId == 13, true)
    drawWrapped(p, "点击输入框后直接按下快捷键组合；主键支持 字母/数字/F1-F12/空格",
      fieldX(), 188, w - fieldX() - 18, 11, C_TEXT3, 0, 2, 20)

    label(p, 232, "窗口布局")
    resetGeomR = Rect(fieldX(), 232, 128, 30)
    drawButton(p, resetGeomR.x, resetGeomR.y, resetGeomR.w, resetGeomR.h, "重置位置/大小",
      BTN_CARD, hoverId == 15, true)

    label(p, 274, "背景不透明度")
    barSliderR = Rect(fieldX(), 274, 250, 30)
    drawSlider(p, barSliderR.x, barSliderR.y, barSliderR.w, (barAlpha - 0.1) / 0.9, hoverId == 16)
    p.text("${Int32(barAlpha * 100.0 + 0.5)}%", barSliderR.x + barSliderR.w + 12, 274, 60, 30,
      12, C_TEXT2, false, 0, true)
  }

  func paintBaseTab(p: Painter): Unit {
    section(p, 86, "启动")
    autoStartR = Rect(18, 120, w - 36, 22)
    drawCheckbox(p, 18, 121, autoStartOn, hoverId == 17, "开机自动启动")
    autoHiddenR = Rect(18, 154, w - 36, 22)
    drawCheckbox(p, 18, 155, autoHiddenOn, hoverId == 18, "启动时隐藏快捷界面")
    drawWrapped(p, "提示：开机自启通过注册表 HKCU\\…\\Run 指向当前程序，移动程序后需要重新保存一次。",
      18, 188, w - 36, 11, C_TEXT3, 0, 3, 19)
    drawWrapped(p, "勾选「启动时隐藏快捷界面」后，每次启动程序都不显示快捷界面，"
      + "可用快捷键或托盘菜单随时呼出；桌面助手仍按自身设置显示。",
      18, 240, w - 36, 11, C_TEXT3, 0, 3, 19)

    p.fillRect(18, 308, w - 36, 1, C_HAIRLINE)
    section(p, 320, "剪贴板历史")
    clipEnabledR = Rect(18, 354, w - 36, 22)
    drawCheckbox(p, 18, 355, clipEnabled, hoverId == 30, "启用剪贴板历史（记录复制的文本与文件）")

    label(p, 388, "唤出快捷键")
    clipHotkeyR = Rect(fieldX(), 388, 170, 30)
    drawHotkeyField(p, clipHotkeyR, clipHotkey, clipHotkeyFocus, clipHotkeyError)
    clipHotkeyResetR = Rect(clipHotkeyR.x + clipHotkeyR.w + 8, 388, 56, 30)
    drawButton(p, clipHotkeyResetR.x, clipHotkeyResetR.y, clipHotkeyResetR.w, clipHotkeyResetR.h, "重置",
      BTN_CARD, hoverId == 32, true)
    drawWrapped(p, "记录上限 200 条；密码管理器标记的内容会自动跳过。",
      fieldX(), 422, w - fieldX() - 18, 11, C_TEXT3, 0, 2, 19)

    label(p, 468, "历史记录")
    clipClearR = Rect(fieldX(), 468, 110, 30)
    drawButton(p, clipClearR.x, clipClearR.y, clipClearR.w, clipClearR.h, "清空历史",
      BTN_DANGER, hoverId == 33, clipCount > 0)
    p.text("已记录 ${clipCount} 条", clipClearR.x + clipClearR.w + 14, 468, 160, 30, 12, C_TEXT2, false, 0, true)

    label(p, 506, "主题色")
    themeRects.clear()
    var tx = fieldX()
    var ti: Int64 = 0
    while (ti < THEME_NAMES.size) {
      let r = Rect(tx, 510, 24, 24)
      themeRects.add(r)
      p.fillRound(r.x, r.y, r.w, r.h, 5, themeSwatch(THEME_NAMES[ti]))
      if (THEME_NAMES[ti] == themeName) {
        p.strokeRound(r.x - 1, r.y - 1, r.w + 2, r.h + 2, 6, C_ACCENT, 2)
        let dot: UInt32 = if (THEME_NAMES[ti] == "white") { 0xFF1D1D21 } else { 0xFFFFFFFF }
        p.fillRound(r.x + 9, r.y + 9, 6, 6, 6, dot)
      } else {
        let hov = hoverId == 34 + Int32(ti)
        p.strokeRound(r.x, r.y, r.w, r.h, 5, if (hov) { C_TEXT2 } else { C_OUTLINE }, 1)
      }
      tx += 34
      ti++
    }
    var shownLabel = themeLabel(themeName)
    if (hoverId >= 34 && hoverId < 40) {
      let hi = Int64(hoverId - 34)
      if (hi < THEME_LABELS.size) {
        shownLabel = THEME_LABELS[hi]
      }
    }
    p.text(shownLabel, tx + 6, 506, 120, 30, 12, C_TEXT2, false, 0, true)

    label(p, 552, "背景图片")
    chooseBgR = Rect(fieldX(), 552, 96, 30)
    drawButton(p, chooseBgR.x, chooseBgR.y, chooseBgR.w, chooseBgR.h, "选择图片…",
      BTN_CARD, hoverId == 40, true)
    clearBgR = Rect(chooseBgR.x + chooseBgR.w + 8, 552, 56, 30)
    drawButton(p, clearBgR.x, clearBgR.y, clearBgR.w, clearBgR.h, "清除",
      BTN_CARD, hoverId == 41, !bgImage.isEmpty())
    let bgName = if (bgImage.isEmpty()) {
      "未设置（使用主题色）"
    } else {
      fileNameOf(bgImage)
    }
    p.text(bgName, clearBgR.x + clearBgR.w + 12, 552, w - (clearBgR.x + clearBgR.w + 12) - 18, 30,
      12, if (bgImage.isEmpty()) { C_TEXT3 } else { C_TEXT2 }, false, 0, true)
  }

  func drawHotkeyField(p: Painter, r: Rect, value: String, focused: Bool, err: Bool): Unit {
    p.fillRound(r.x, r.y, r.w, r.h, 4, C_INPUT)
    if (focused) {
      p.fillRect(r.x + 1, r.y + r.h - 2, r.w - 2, 2, C_ACCENT)
    } else {
      p.fillRect(r.x + 1, r.y + r.h - 1, r.w - 2, 1, C_OUTLINE)
    }
    if (err) {
      p.text("至少需要一个修饰键", r.x + 10, r.y, r.w - 20, r.h, 12, C_DANGER, false, 0, true)
    } else if (value.isEmpty()) {
      p.text("点击后按下快捷键组合", r.x + 10, r.y, r.w - 20, r.h, 12, C_TEXT3, false, 0, true)
    } else {
      p.text(value, r.x + 10, r.y, r.w - 20, r.h, 13, C_TEXT, false, 0, true)
    }
  }

  func paintDeskTab(p: Painter): Unit {
    section(p, 86, "桌面助手")
    dEnabledR = Rect(18, 120, w - 36, 22)
    drawCheckbox(p, 18, 121, deskEnabled, hoverId == 20, "启用桌面助手（钉在桌面层的收纳面板）")

    label(p, 154, "托管目录")
    dirR = Rect(fieldX(), 154, fieldW() - 78, 30)
    drawField(p, dirField, dirR.x, dirR.y, dirR.w, dirR.h, dirFocus, caretOn)
    browseR = Rect(dirR.x + dirR.w + 8, 154, 70, 30)
    drawButton(p, browseR.x, browseR.y, browseR.w, browseR.h, "浏览…", BTN_CARD, hoverId == 22, true)

    label(p, 196, "背景不透明度")
    deskSliderR = Rect(fieldX(), 196, 250, 30)
    drawSlider(p, deskSliderR.x, deskSliderR.y, deskSliderR.w, (deskAlpha - 0.1) / 0.9, hoverId == 25)
    p.text("${Int32(deskAlpha * 100.0 + 0.5)}%", deskSliderR.x + deskSliderR.w + 12, 196, 60, 30,
      12, C_TEXT2, false, 0, true)

    label(p, 238, "打开文件/目录")
    clickR = Rect(fieldX(), 238, 160, 30)
    p.fillRound(clickR.x, clickR.y, clickR.w, clickR.h, 4, if (hoverId == 26) { C_INPUT_HOVER } else { C_INPUT })
    p.strokeRound(clickR.x, clickR.y, clickR.w, clickR.h, 4, C_STROKE, 1)
    p.text(if (deskSingle) { "单击打开" } else { "双击打开" }, clickR.x + 10, clickR.y,
      clickR.w - 34, clickR.h, 12, C_TEXT, false, 0, true)
    drawChevron(p, clickR.x + clickR.w - 16, clickR.y + clickR.h / 2, false, C_TEXT2)

    p.fillRect(18, 284, w - 36, 1, C_HAIRLINE)
    section(p, 296, "文件收纳")
    sweepR = Rect(18, 328, 210, 30)
    refreshR = Rect(sweepR.x + sweepR.w + 10, 328, 130, 30)
    rulesR = Rect(refreshR.x + refreshR.w + 10, 328, 128, 30)
    drawButton(p, sweepR.x, sweepR.y, sweepR.w, sweepR.h, "把桌面文件搬进托管目录",
      BTN_CARD, hoverId == 27, !sweeping)
    drawButton(p, refreshR.x, refreshR.y, refreshR.w, refreshR.h, "刷新桌面助手",
      BTN_CARD, hoverId == 28, true)
    drawButton(p, rulesR.x, rulesR.y, rulesR.w, rulesR.h, "收纳规则…",
      BTN_CARD, hoverId == 29, true)
    if (!deskStatus.isEmpty()) {
      drawWrapped(p, deskStatus, 18, 364, w - 36, 12, C_TEXT2, 0, 2, 21)
    }
    drawWrapped(p, "说明：开启时会把 Windows 桌面上的文件与文件夹一次性移入托管目录（不删除任何文件）；"
      + "之后可直接把文件拖进桌面助手窗口收纳。窗口右上角锁形按钮可锁定/解锁，解锁后可拖动标题栏移动、拖拽四边缩放；"
      + "窗口内没有关闭按钮，只在此处启用或关闭。",
      18, 410, w - 36, 11, C_TEXT3, 0, 4, 19)

    p.fillRect(18, 504, w - 36, 1, C_HAIRLINE)
    section(p, 514, "收纳记录")
    let info = desk.lastBatch()
    undoR = Rect(18, 548, 130, 30)
    drawButton(p, undoR.x, undoR.y, undoR.w, undoR.h, "撤销上次收纳",
      BTN_CARD, hoverId == 42, info.id > 0 && info.count > 0)
    let infoText = if (info.id > 0 && info.count > 0) {
      "上次：${info.timeText} · ${info.count} 项"
    } else {
      "暂无收纳记录"
    }
    p.text(infoText, undoR.x + undoR.w + 12, undoR.y, w - (undoR.x + undoR.w + 12) - 18, 30,
      12, if (info.id > 0 && info.count > 0) { C_TEXT2 } else { C_TEXT3 }, false, 0, true)
    drawWrapped(p, "撤销会把上次收纳的项目移回原位置；同名或已移动/删除的会跳过。",
      18, 586, w - 36, 11, C_TEXT3, 0, 1, 19)
  }

  /* ---------- 命中 ---------- */

  func hitId(cx: Int32, cy: Int32): Int32 {
    if (closeR.contains(cx, cy)) { return 1 }
    if (tab0R.contains(cx, cy)) { return 2 }
    if (tab1R.contains(cx, cy)) { return 3 }
    if (tab2R.contains(cx, cy)) { return 6 }
    if (saveR.contains(cx, cy)) { return 4 }
    if (cancelR.contains(cx, cy)) { return 5 }
    if (tab == 0) {
      if (autoStartR.contains(cx, cy)) { return 17 }
      if (autoHiddenR.contains(cx, cy)) { return 18 }
      if (clipEnabledR.contains(cx, cy)) { return 30 }
      if (clipHotkeyR.contains(cx, cy)) { return 31 }
      if (clipHotkeyResetR.contains(cx, cy)) { return 32 }
      if (clipClearR.contains(cx, cy)) { return 33 }
      if (chooseBgR.contains(cx, cy)) { return 40 }
      if (clearBgR.contains(cx, cy)) { return 41 }
      var ti: Int64 = 0
      while (ti < themeRects.size) {
        if (themeRects[ti].contains(cx, cy)) {
          return 34 + Int32(ti)
        }
        ti++
      }
    } else if (tab == 1) {
      if (cEnabledR.contains(cx, cy)) { return 10 }
      if (hotkeyR.contains(cx, cy)) { return 11 }
      if (hotkeyResetR.contains(cx, cy)) { return 12 }
      if (manageHotkeyR.contains(cx, cy)) { return 13 }
      if (resetGeomR.contains(cx, cy)) { return 15 }
      if (Rect(barSliderR.x - 4, barSliderR.y, barSliderR.w + 8, barSliderR.h).contains(cx, cy)) { return 16 }
    } else {
      if (dEnabledR.contains(cx, cy)) { return 20 }
      if (dirR.contains(cx, cy)) { return 21 }
      if (browseR.contains(cx, cy)) { return 22 }
      if (Rect(deskSliderR.x - 4, deskSliderR.y, deskSliderR.w + 8, deskSliderR.h).contains(cx, cy)) { return 25 }
      if (clickR.contains(cx, cy)) { return 26 }
      if (sweepR.contains(cx, cy)) { return 27 }
      if (refreshR.contains(cx, cy)) { return 28 }
      if (rulesR.contains(cx, cy)) { return 29 }
      if (undoR.contains(cx, cy)) { return 42 }
    }
    return 0
  }

  public override func onMove(cx: Int32, cy: Int32): Unit {
    if (pressed && dragSlider == 16) {
      barAlpha = 0.1 + 0.9 * sliderValue(barSliderR.x, barSliderR.w, cx)
      hooks.previewBarAlpha(barAlpha)
      repaint()
      return
    }
    if (pressed && dragSlider == 25) {
      deskAlpha = 0.1 + 0.9 * sliderValue(deskSliderR.x, deskSliderR.w, cx)
      hooks.previewDeskAlpha(deskAlpha)
      repaint()
      return
    }
    if (pressed && movingWin) {
      let (sx, sy) = curScreen()
      let wa = workArea()
      let minX = Int32(Float64(wa.left) / Float64(UI_SCALE))
      let minY = Int32(Float64(wa.top) / Float64(UI_SCALE))
      let maxX = Int32(Float64(wa.right) / Float64(UI_SCALE)) - w
      let maxY = Int32(Float64(wa.bottom) / Float64(UI_SCALE)) - h
      var nx = sx - dragOffX
      var ny = sy - dragOffY
      if (nx < minX) { nx = minX }
      if (ny < minY) { ny = minY }
      if (nx > maxX) { nx = maxX }
      if (ny > maxY) { ny = maxY }
      if (nx != x || ny != y) {
        moveTo(nx, ny)
      }
      cursor(IDC_SIZEALL)
      return
    }
    let id = hitId(cx, cy)
    if (id != hoverId) {
      hoverId = id
      repaint()
    }
    if (id != 0) {
      cursor(IDC_HAND)
    } else if (id == 21 || dirR.contains(cx, cy)) {
      cursor(IDC_IBEAM)
    } else {
      cursor(IDC_ARROW)
    }
  }

  public override func onDown(cx: Int32, cy: Int32): Unit {
    let id = hitId(cx, cy)
    dirFocus = id == 21
    hotkeyFocus = id == 11
    clipHotkeyFocus = id == 31
    if (id == 21) {
      dirField.placeCaretAt(cx, dirR.x + 10, dirField.scroll)
    }
    if (id == 16 || id == 25) {
      dragSlider = id
      if (id == 16) {
        barAlpha = 0.1 + 0.9 * sliderValue(barSliderR.x, barSliderR.w, cx)
        hooks.previewBarAlpha(barAlpha)
      } else {
        deskAlpha = 0.1 + 0.9 * sliderValue(deskSliderR.x, deskSliderR.w, cx)
        hooks.previewDeskAlpha(deskAlpha)
      }
    }
    if (id == 11) {
      hotkeyError = false
    }
    if (id == 31) {
      clipHotkeyError = false
    }
    if (id == 0) {
      movingWin = true
      let (sx, sy) = curScreen()
      dragOffX = sx - x
      dragOffY = sy - y
      cursor(IDC_SIZEALL)
    }
    repaint()
  }

  func curScreen(): (Int32, Int32) {
    var sp = POINT2()
    unsafe { GetCursorPos(inout sp) }
    return (Int32(Float64(sp.x) / Float64(UI_SCALE)), Int32(Float64(sp.y) / Float64(UI_SCALE)))
  }

  public override func onUp(cx: Int32, cy: Int32): Unit {

    if (movingWin) {
      movingWin = false
      repaint()
      return
    }
    let was = dragSlider
    dragSlider = 0
    if (was != 0) {
      return
    }
    let id = hitId(cx, cy)
    if (id == 0) {
      return
    }
    if (id == 1) {
      closeWindow()
    } else if (id == 2) {
      tab = 0
      dirFocus = false
      hotkeyFocus = false
      clipHotkeyFocus = false
      repaint()
    } else if (id == 3) {
      tab = 1
      dirFocus = false
      hotkeyFocus = false
      clipHotkeyFocus = false
      repaint()
    } else if (id == 6) {
      tab = 2
      dirFocus = false
      hotkeyFocus = false
      clipHotkeyFocus = false
      repaint()
    } else if (id == 4) {
      save()
    } else if (id == 5) {
      closeWindow()
    } else if (id == 10) {
      enabledOn = !enabledOn
      repaint()
    } else if (id == 12) {
      hotkey = "CTRL+ALT+H"
      hotkeyError = false
      repaint()
    } else if (id == 13) {
      hooks.manageHotkeys()
      repaint()
    } else if (id == 15) {
      hooks.resetBarGeometry()
      repaint()
    } else if (id == 17) {
      autoStartOn = !autoStartOn
      repaint()
    } else if (id == 18) {
      autoHiddenOn = !autoHiddenOn
      repaint()
    } else if (id == 30) {
      clipEnabled = !clipEnabled
      repaint()
    } else if (id == 32) {
      clipHotkey = "CTRL+ALT+V"
      clipHotkeyError = false
      repaint()
    } else if (id == 33) {
      clearClipHistory()
    } else if (id >= 34 && id < 40) {
      let ti = Int64(id - 34)
      if (ti < THEME_NAMES.size) {
        themeName = THEME_NAMES[ti]
        hooks.applyTheme(themeName)
        repaint()
      }
    } else if (id == 40) {
      setTopmost(false)
      let picked = pickImageFile(hwnd, "选择窗口背景图片")
      setTopmost(true)
      unsafe { SetForegroundWindow(hwnd) }
      if (!picked.isEmpty()) {
        bgImage = picked
        hooks.applyBackgroundImage(bgImage)
        repaint()
      } else {
        repaint()
      }
    } else if (id == 41) {
      bgImage = ""
      hooks.applyBackgroundImage("")
      repaint()
    } else if (id == 20) {
      deskEnabled = !deskEnabled
      repaint()
    } else if (id == 22) {
      // 设置窗恒为置顶；原生选择框不是置顶层，先临时取消置顶并交回焦点
      setTopmost(false)
      let picked = pickFolder(hwnd, "选择桌面助手的托管目录")
      setTopmost(true)
      unsafe { SetForegroundWindow(hwnd) }
      if (!picked.isEmpty()) {
        dirField = Field(picked)
        dirField.caret = Int64(picked.toRuneArray().size)
        repaint()
      } else {
        repaint()
      }
    } else if (id == 26) {
      clickMenu()
    } else if (id == 27) {
      sweepNow()
    } else if (id == 28) {
      hooks.deskRefresh()
      deskStatus = "已刷新桌面助手"
      repaint()
    } else if (id == 29) {
      // 设置窗恒为置顶；对话框后开也置顶，关闭后交回焦点
      let changed = manageRules(desk)
      unsafe { SetForegroundWindow(hwnd) }
      if (changed) {
        hooks.deskRefresh()
        deskStatus = "收纳规则已更新"
      }
      repaint()
    } else if (id == 42) {
      undoDeskCollect()
    }
  }

  func undoDeskCollect(): Unit {
    let info = desk.lastBatch()
    if (info.id == 0 || info.count <= 0) {
      deskStatus = "没有可撤销的收纳记录"
      repaint()
      return
    }
    if (!askConfirm("撤销上次收纳",
      "将把最近一次收纳的 ${info.count} 项移回原位置：\n${info.timeText}"
      + "\n原位置已有同名项或文件已被移动/删除的会跳过。", "撤销")) {
      return
    }
    let r = desk.undoLast()
    var msg = "已移回 ${r.restored} 项"
    if (!r.failed.isEmpty()) {
      msg += "，跳过 ${r.failed.size} 项"
    }
    deskStatus = msg
    hooks.deskRefresh()
    repaint()
  }

  func clearClipHistory(): Unit {
    let n = st.clipCount()
    if (n <= 0) {
      return
    }
    if (!askConfirm("清空剪贴板历史", "确定清空全部 ${n} 条记录吗？此操作不可撤销。", "清空")) {
      return
    }
    st.clipClear()
    clipCount = st.clipCount()
    repaint()
  }

  func clickMenu(): Unit {
    let items = ArrayList<MenuItemSpec>()
    let a = menuSpec(1, "单击打开")
    a.checked = deskSingle
    let b = menuSpec(2, "双击打开")
    b.checked = !deskSingle
    items.add(a)
    items.add(b)
    var sp = POINT2()
    unsafe { GetCursorPos(inout sp) }
    let cmd = popupMenu(hwnd, items, sp.x, sp.y)
    if (cmd == 1) {
      deskSingle = true
      repaint()
    } else if (cmd == 2) {
      deskSingle = false
      repaint()
    }
  }

  func sweepNow(): Unit {
    let text = dirField.text.trimAscii()
    if (text.isEmpty()) {
      showInfo("提示", "请先指定托管目录")
      return
    }
    if (!askConfirm("收纳桌面文件",
      "将把 Windows 桌面上的文件与文件夹移动到\n" + text
      + "\n（仅移动，不删除；同名会自动加序号）", "开始搬移")) {
      return
    }
    sweeping = true
    deskStatus = "正在搬移桌面文件…"
    repaint()
    let r = desk.sweep()
    sweeping = false
    var msg = "已搬移 ${r.moved} 项"
    if (!r.failed.isEmpty()) {
      var i: Int64 = 0
      var joined = ""
      while (i < Int64(r.failed.size) && i < 3) {
        if (!joined.isEmpty()) {
          joined += "；"
        }
        joined += r.failed[i]
        i++
      }
      msg += "，失败 ${r.failed.size} 项：${joined}"
    }
    deskStatus = msg
    deskEnabled = true
    desk.setEnabled(true)
    hooks.deskApplyEnabled(true)
    hooks.deskRefresh()
    repaint()
  }

  /* ---------- 键盘 ---------- */

  func hotkeyMods(): Int64 {
    return hkMods()
  }

  func captureHotkey(vk: Int32, isClip: Bool): Unit {
    if (vk == 0x10 || vk == 0x11 || vk == 0x12 || vk == 0x5B || vk == 0x5C || vk == 0x5D) {
      return
    }
    let keyName = hkKeyName(vk)
    if (keyName.isEmpty()) {
      return
    }
    let m = hotkeyMods()
    if (m == 0) {
      if (isClip) {
        clipHotkeyError = true
      } else {
        hotkeyError = true
      }
      repaint()
      return
    }
    let spec = hkModSpec(m)
    if (isClip) {
      clipHotkey = spec + keyName
      clipHotkeyError = false
    } else {
      hotkey = spec + keyName
      hotkeyError = false
    }
    repaint()
  }

  public override func onSysKey(vk: Int32): Bool {
    if (hotkeyFocus) {
      captureHotkey(vk, false)
      return true
    }
    if (clipHotkeyFocus) {
      captureHotkey(vk, true)
      return true
    }
    return false
  }

  public override func onKey(vk: Int32): Unit {
    if (hotkeyFocus) {
      captureHotkey(vk, false)
      return
    }
    if (clipHotkeyFocus) {
      captureHotkey(vk, true)
      return
    }
    if (dirFocus) {
      if (vk == 0x08) {
        if (dirField.composing.isEmpty()) {
          dirField.backspace()
          repaint()
        }
        return
      }
      if (vk == 0x2E) {
        dirField.delAt()
        repaint()
        return
      }
      if (vk == 0x25) {
        dirField.caretLeft()
        repaint()
        return
      }
      if (vk == 0x27) {
        dirField.caretRight()
        repaint()
        return
      }
      if (vk == 0x24) {
        dirField.caret = 0
        repaint()
        return
      }
      if (vk == 0x23) {
        dirField.caret = Int64(dirField.text.toRuneArray().size)
        repaint()
        return
      }
      let ctrl = (Int64(unsafe { GetKeyState(0x11) }) & 0x8000) != 0
      if (ctrl && vk == 0x56) {
        let t = clipboardText()
        var clean = ""
        for (r in t.toRuneArray()) {
          if (UInt32(r) >= 32) {
            clean += r.toString()
          }
        }
        dirField.insert(clean)
        repaint()
        return
      }
    }
    if (vk == 0x0D) {
      save()
    } else if (vk == 0x1B) {
      closeWindow()
    }
  }

  public override func onChar(ch: UInt32): Unit {
    if (!dirFocus) {
      return
    }
    if (ch < 32) {
      return
    }
    if (ch < 0x80 && unsafe { GetTickCount() } - lastImeTick < 80) {
      return
    }
    var ok = false
    if (ch <= 0x10FFFF) {
      try {
        dirField.insert(Rune(ch).toString())
        ok = true
      } catch (e: Exception) {
        ok = false
      }
    }
    if (ok) {
      repaint()
    }
  }

  public override func onImeStart(): Unit {
    if (dirFocus) {
      imePlace(hwnd, dirField.caretX, dirField.caretY, scale)
    }
  }

  public override func onImeComposition(flags: Int32): Unit {
    if (!dirFocus) {
      return
    }
    if ((flags & GCS_RESULTSTR) != 0) {
      let s = imeString(hwnd, GCS_RESULTSTR)
      if (!s.isEmpty()) {
        dirField.insert(s)
        lastImeTick = unsafe { GetTickCount() }
      }
      dirField.composing = ""
      repaint()
    } else if ((flags & GCS_COMPSTR) != 0) {
      dirField.composing = imeString(hwnd, GCS_COMPSTR)
      repaint()
    }
    imePlace(hwnd, dirField.caretX, dirField.caretY, scale)
  }

  public override func onImeEnd(): Unit {
    if (dirFocus && !dirField.composing.isEmpty()) {
      dirField.composing = ""
      repaint()
    }
  }

  public override func onTimer(id: UIntNative): Unit {
    if (id == 1) {
      caretOn = !caretOn
      if (dirFocus) {
        repaint()
      }
    }
  }

  /* ---------- 保存 ---------- */

  func save(): Unit {
    let dir = dirField.text.trimAscii()
    if (deskEnabled && dir.isEmpty()) {
      showInfo("无法保存", "启用桌面助手必须指定一个托管目录")
      return
    }
    if (clipEnabled && clipHotkey.isEmpty()) {
      showInfo("无法保存", "请为剪贴板历史设置快捷键")
      return
    }
    if (clipEnabled && clipHotkey == hotkey) {
      showInfo("快捷键冲突", "剪贴板历史与快捷界面不能使用同一个快捷键")
      return
    }
    for (hk in st.hotkeys()) {
      if (sameHotkey(hotkey, hk.spec)) {
        showInfo("快捷键冲突", "「显示/隐藏快捷键」与自定义快捷键「${hk.name}」（${hk.spec}）冲突，请先修改其中一项")
        return
      }
      if (clipEnabled && sameHotkey(clipHotkey, hk.spec)) {
        showInfo("快捷键冲突", "剪贴板历史快捷键与自定义快捷键「${hk.name}」（${hk.spec}）冲突，请先修改其中一项")
        return
      }
    }
    let newlyEnabled = deskEnabled && !persistedDeskEnabled
    if (newlyEnabled) {
      if (!askConfirm("收纳桌面文件",
        "将把 Windows 桌面上的文件与文件夹移动到\n" + dir
        + "\n（仅移动，不删除；同名会自动加序号）", "开始搬移")) {
        return
      }
    }

    st.putSetting("quickbar.enabled", if (enabledOn) { "true" } else { "false" })
    st.putSetting("quickbar.hotkey", hotkey)
    st.putSetting("clip.enabled", if (clipEnabled) { "true" } else { "false" })
    st.putSetting("clip.hotkey", clipHotkey)
    st.putSetting("autostart.enabled", if (autoStartOn) { "true" } else { "false" })
    st.putSetting("autostart.hidden", if (autoHiddenOn) { "true" } else { "false" })
    // 列数改为随窗口宽度自适应，清理旧版遗留的固定列数设置
    st.delSetting("ui.bar.columns")
    st.delSetting("ui.desk.columns")
    st.putSetting("ui.bar.alpha", barAlpha.toString())
    st.putSetting("ui.desk.click", if (deskSingle) { "single" } else { "double" })
    st.putSetting("ui.desk.alpha", deskAlpha.toString())
    st.putSetting("ui.theme", themeName)
    st.putSetting("ui.bg.image", bgImage)
    desk.setBaseDir(dir)

    persistedTheme = themeName
    persistedBgImage = bgImage
    hooks.applyTheme(themeName)
    hooks.applyBackgroundImage(bgImage)
    hooks.previewBarAlpha(barAlpha)
    hooks.applyQuickbarEnabled(enabledOn)
    hooks.applyHotkey(hotkey)
    hooks.applyClipHotkey(clipHotkey)
    hooks.deskSetSingleClick(deskSingle)
    hooks.previewDeskAlpha(deskAlpha)

    let atErr = autoStartSet(autoStartOn, autoHiddenOn)
    if (!atErr.isEmpty()) {
      showInfo("开机自启设置失败", atErr)
    }

    if (deskEnabled) {
      desk.setEnabled(true)
      hooks.deskApplyEnabled(true)
      if (newlyEnabled && !dir.isEmpty()) {
        sweeping = true
        deskStatus = "正在搬移桌面文件…"
        let r = desk.sweep()
        sweeping = false
        var msg = "已搬移 ${r.moved} 项"
        if (!r.failed.isEmpty()) {
          msg += "，失败 ${r.failed.size} 项"
        }
        deskStatus = msg
        deskRefreshStatus(msg)
      }
      hooks.deskRefresh()
    } else {
      desk.setEnabled(false)
      hooks.deskApplyEnabled(false)
    }
    persistedDeskEnabled = deskEnabled
    persistedDir = dir
    persistedBarAlpha = barAlpha
    persistedDeskAlpha = deskAlpha
    hide()
  }

  func deskRefreshStatus(msg: String): Unit {
    deskStatus = msg
  }

  public override func onDestroy(): Unit {
    unsafe { KillTimer(hwnd, 1) }
  }
}