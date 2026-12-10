package zhex

import std.collection.*
import std.convert.*

class AppShortcut {
  var id: Int64 = 0
  var name: String = ""
  var targetPath: String = ""
  var iconPath: String = ""
  var sortOrder: Int64 = 0
  var kind: String = "app"
  var categoryId: Int64 = -1
}

class AppCategory {
  var id: Int64 = 0
  var name: String = ""
  var linkDir: String = ""
  var sortOrder: Int64 = 0

  func linked(): Bool {
    return !linkDir.isEmpty()
  }
}

class AppHotkey {
  var id: Int64 = 0
  var name: String = ""
  var spec: String = ""
  var target: String = ""
}

class ClipEntry {
  var id: Int64 = 0
  var kind: String = "text"
  var name: String = ""
  var content: String = ""
  var timeText: String = ""
  var pinned: Bool = false
}

class DeskMove {
  var id: Int64 = 0
  var batch: Int64 = 0
  var src: String = ""
  var dst: String = ""
}

class DeskBatchInfo {
  var id: Int64 = 0
  var timeText: String = ""
  var count: Int64 = 0
}

class Db {
  var h: CPointer<Unit> = CPointer<Unit>()

  init(path: String) {
    var d: CPointer<Unit> = CPointer<Unit>()
    let p = toUtf8(path)
    let rc = unsafe { sqlite3_open(p, inout d) }
    unsafe { LibC.free(p) }
    if (rc == 0) {
      this.h = d
    }
    logLine("sqlite open rc=${rc} path=${path}")
  }

  func ok(): Bool {
    return !h.isNull()
  }

  func exec(sql: String): Bool {
    let p = toUtf8(sql)
    let rc = unsafe { sqlite3_exec(h, p, CPointer<Unit>(), CPointer<Unit>(), CPointer<CPointer<UInt8>>()) }
    unsafe { LibC.free(p) }
    if (rc != 0) {
      logLine("sql error ${rc}: ${errMsg()} :: ${sql}")
    }
    return rc == 0
  }

  func errMsg(): String {
    return fromUtf8(unsafe { sqlite3_errmsg(h) })
  }

  func lastId(): Int64 {
    return unsafe { sqlite3_last_insert_rowid(h) }
  }

  func stmt(sql: String): Stmt {
    return Stmt(this, sql)
  }
}

class Stmt {
  var db: Db
  var st: CPointer<Unit> = CPointer<Unit>()

  init(db: Db, sql: String) {
    this.db = db
    let p = toUtf8(sql)
    var s: CPointer<Unit> = CPointer<Unit>()
    let rc = unsafe { sqlite3_prepare_v2(db.h, p, -1, inout s, CPointer<CPointer<UInt8>>()) }
    unsafe { LibC.free(p) }
    if (rc == 0) {
      this.st = s
    } else {
      logLine("sql prepare failed ${rc}: ${db.errMsg()} :: ${sql}")
    }
  }

  func bind(i: Int32, v: Int64): Unit {
    unsafe { sqlite3_bind_int64(st, i, v) }
  }

  func bindText(i: Int32, s: String): Unit {
    let p = toUtf8(s)
    unsafe { sqlite3_bind_text(st, i, p, -1, -1) }
    unsafe { LibC.free(p) }
  }

  func bindNull(i: Int32): Unit {
    unsafe { sqlite3_bind_null(st, i) }
  }

  func step(): Bool {
    return unsafe { sqlite3_step(st) } == 100
  }

  func isNull(col: Int32): Bool {
    return unsafe { sqlite3_column_type(st, col) } == 5
  }

  func int(col: Int32): Int64 {
    return unsafe { sqlite3_column_int64(st, col) }
  }

  func text(col: Int32): String {
    if (isNull(col)) {
      return ""
    }
    return fromUtf8(unsafe { sqlite3_column_text(st, col) })
  }

  func close(): Unit {
    if (!st.isNull()) {
      unsafe { sqlite3_finalize(st) }
      st = CPointer<Unit>()
    }
  }
}

func q(v: String): String {
  var out = "'"
  for (r in v.toRuneArray()) {
    let c = Int64(UInt32(r))
    if (c == 39) {
      out += "''"
    } else {
      out += r.toString()
    }
  }
  return out + "'"
}

class Storage {
  var db: Db
  var settings: HashMap<String, String> = HashMap<String, String>()

  init(path: String) {
    this.db = Db(path)
    createSchema()
    loadSettings()
  }

  func createSchema(): Unit {
    db.exec("CREATE TABLE IF NOT EXISTS app_shortcut (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, target_path TEXT NOT NULL UNIQUE, icon_path TEXT, sort_order INTEGER NOT NULL DEFAULT 0, create_time TEXT NOT NULL DEFAULT (datetime('now')))")
    db.exec("CREATE TABLE IF NOT EXISTS app_setting (key TEXT PRIMARY KEY, value TEXT)")
    db.exec("CREATE TABLE IF NOT EXISTS app_category (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, link_dir TEXT, sort_order INTEGER NOT NULL DEFAULT 0)")
    addColumn("app_shortcut", "kind", "ALTER TABLE app_shortcut ADD COLUMN kind TEXT NOT NULL DEFAULT 'app'")
    addColumn("app_shortcut", "category_id", "ALTER TABLE app_shortcut ADD COLUMN category_id INTEGER")
    db.exec("CREATE TABLE IF NOT EXISTS clip_history (id INTEGER PRIMARY KEY AUTOINCREMENT, kind TEXT NOT NULL, content TEXT NOT NULL, hash TEXT NOT NULL, create_time TEXT NOT NULL DEFAULT (datetime('now')))")
    addColumn("clip_history", "pinned", "ALTER TABLE clip_history ADD COLUMN pinned INTEGER NOT NULL DEFAULT 0")
    db.exec("CREATE INDEX IF NOT EXISTS idx_clip_hash ON clip_history(hash)")
    db.exec("CREATE TABLE IF NOT EXISTS clip_snippet (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, content TEXT NOT NULL, create_time TEXT NOT NULL DEFAULT (datetime('now')))")
    db.exec("CREATE TABLE IF NOT EXISTS desk_batch (id INTEGER PRIMARY KEY AUTOINCREMENT, create_time TEXT NOT NULL)")
    db.exec("CREATE TABLE IF NOT EXISTS desk_move (id INTEGER PRIMARY KEY AUTOINCREMENT, batch INTEGER NOT NULL, src TEXT NOT NULL, dst TEXT NOT NULL)")
    db.exec("CREATE TABLE IF NOT EXISTS app_hotkey (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, spec TEXT NOT NULL, target TEXT NOT NULL, create_time TEXT NOT NULL DEFAULT (datetime('now')))")
  }

  /** 幂等迁移：列已存在时跳过，避免每次启动刷 sql error 日志 */
  func addColumn(table: String, col: String, ddl: String): Unit {
    var exists = false
    let s = db.stmt("PRAGMA table_info(${table})")
    while (s.step()) {
      if (s.text(1) == col) {
        exists = true
      }
    }
    s.close()
    if (!exists) {
      db.exec(ddl)
    }
  }

  func loadSettings(): Unit {
    settings.clear()
    let s = db.stmt("SELECT key, value FROM app_setting")
    while (s.step()) {
      settings[s.text(0)] = s.text(1)
    }
    s.close()
  }

  func setting(key: String, def: String): String {
    if (settings.contains(key)) {
      return settings[key]
    }
    return def
  }

  func intSetting(key: String, def: Int64): Int64 {
    let v = setting(key, "")
    if (v.isEmpty()) {
      return def
    }
    try {
      return Int64.parse(v)
    } catch (e: Exception) {
      // JavaFX 版本把这些尺寸写成小数（如 692.6666870117188），按 double 兜底再取整
      try {
        return Int64(Float64.parse(v))
      } catch (e2: Exception) {
        return def
      }
    }
  }

  func doubleSetting(key: String, def: Float64): Float64 {
    let v = setting(key, "")
    if (v.isEmpty()) {
      return def
    }
    try {
      return Float64.parse(v)
    } catch (e: Exception) {
      return def
    }
  }

  func putSetting(key: String, value: String): Unit {
    settings[key] = value
    db.exec("INSERT INTO app_setting(key,value) VALUES(${q(key)},${q(value)}) ON CONFLICT(key) DO UPDATE SET value=excluded.value")
  }

  func delSetting(key: String): Unit {
    if (settings.contains(key)) {
      settings.remove(key)
    }
    db.exec("DELETE FROM app_setting WHERE key=${q(key)}")
  }

  /* ---------- 快捷方式 ---------- */

  func shortcuts(): ArrayList<AppShortcut> {
    let list = ArrayList<AppShortcut>()
    let s = db.stmt("SELECT id,name,target_path,icon_path,sort_order,kind,category_id FROM app_shortcut ORDER BY sort_order,id")
    while (s.step()) {
      let a = AppShortcut()
      a.id = s.int(0)
      a.name = s.text(1)
      a.targetPath = s.text(2)
      a.iconPath = s.text(3)
      a.sortOrder = s.int(4)
      a.kind = if (s.isNull(5)) { "app" } else { s.text(5) }
      a.categoryId = if (s.isNull(6)) { -1 } else { s.int(6) }
      list.add(a)
    }
    s.close()
    return list
  }

  func shortcutByTarget(target: String): Option<AppShortcut> {
    for (a in shortcuts()) {
      if (sameText(a.targetPath, target)) {
        return Some(a)
      }
    }
    return None
  }

  func maxSortOrder(): Int64 {
    let s = db.stmt("SELECT COALESCE(MAX(sort_order),-1) FROM app_shortcut")
    var v: Int64 = -1
    if (s.step()) {
      v = s.int(0)
    }
    s.close()
    return v
  }

  func addShortcut(name: String, target: String, kind: String, categoryId: Int64): Int64 {
    let cat = if (categoryId < 0) { "NULL" } else { categoryId.toString() }
    db.exec("INSERT INTO app_shortcut(name,target_path,icon_path,sort_order,kind,category_id,create_time) VALUES(${q(name)},${q(target)},'',${maxSortOrder() + 1},${q(kind)},${cat},datetime('now'))")
    return db.lastId()
  }

  func deleteShortcut(id: Int64): Unit {
    db.exec("DELETE FROM app_shortcut WHERE id=${id}")
  }

  func renameShortcut(id: Int64, name: String): Unit {
    db.exec("UPDATE app_shortcut SET name=${q(name)} WHERE id=${id}")
  }

  func moveShortcutCategory(id: Int64, categoryId: Int64): Unit {
    let cat = if (categoryId < 0) { "NULL" } else { categoryId.toString() }
    db.exec("UPDATE app_shortcut SET category_id=${cat} WHERE id=${id}")
  }

  func reorderShortcuts(ids: ArrayList<Int64>): Unit {
    var i: Int64 = 0
    for (id in ids) {
      db.exec("UPDATE app_shortcut SET sort_order=${i} WHERE id=${id}")
      i++
    }
  }

  func updateIcon(id: Int64, icon: String): Unit {
    db.exec("UPDATE app_shortcut SET icon_path=${q(icon)} WHERE id=${id}")
  }

  func updateShortcutTarget(id: Int64, target: String): Unit {
    db.exec("UPDATE app_shortcut SET target_path=${q(target)} WHERE id=${id}")
  }

  /* ---------- 分类 ---------- */

  func categories(): ArrayList<AppCategory> {
    let list = ArrayList<AppCategory>()
    let s = db.stmt("SELECT id,name,link_dir,sort_order FROM app_category ORDER BY sort_order,id")
    while (s.step()) {
      let c = AppCategory()
      c.id = s.int(0)
      c.name = s.text(1)
      c.linkDir = s.text(2)
      c.sortOrder = s.int(3)
      list.add(c)
    }
    s.close()
    return list
  }

  func addCategory(name: String, linkDir: String): Int64 {
    var maxOrder: Int64 = -1
    let s = db.stmt("SELECT COALESCE(MAX(sort_order),-1) FROM app_category")
    if (s.step()) {
      maxOrder = s.int(0)
    }
    s.close()
    let link = if (linkDir.isEmpty()) { "NULL" } else { q(linkDir) }
    db.exec("INSERT INTO app_category(name,link_dir,sort_order) VALUES(${q(name)},${link},${maxOrder + 1})")
    return db.lastId()
  }

  func renameCategory(id: Int64, name: String): Unit {
    db.exec("UPDATE app_category SET name=${q(name)} WHERE id=${id}")
  }

  func deleteCategory(id: Int64): Unit {
    db.exec("UPDATE app_shortcut SET category_id=NULL WHERE category_id=${id}")
    db.exec("DELETE FROM app_category WHERE id=${id}")
  }

  /* ---------- 自定义快捷键 ---------- */

  func hotkeys(): ArrayList<AppHotkey> {
    let list = ArrayList<AppHotkey>()
    let s = db.stmt("SELECT id,name,spec,target FROM app_hotkey ORDER BY id")
    while (s.step()) {
      let h = AppHotkey()
      h.id = s.int(0)
      h.name = s.text(1)
      h.spec = s.text(2)
      h.target = s.text(3)
      list.add(h)
    }
    s.close()
    return list
  }

  func addHotkey(name: String, spec: String, target: String): Int64 {
    db.exec("INSERT INTO app_hotkey(name,spec,target,create_time) VALUES(${q(name)},${q(spec)},${q(target)},datetime('now'))")
    return db.lastId()
  }

  func updateHotkey(id: Int64, name: String, spec: String, target: String): Unit {
    db.exec("UPDATE app_hotkey SET name=${q(name)}, spec=${q(spec)}, target=${q(target)} WHERE id=${id}")
  }

  func deleteHotkey(id: Int64): Unit {
    db.exec("DELETE FROM app_hotkey WHERE id=${id}")
  }

  /* ---------- 剪贴板历史 ---------- */

  func clipMax(): Int64 {
    let v = intSetting("clip.max", 200)
    if (v < 20) {
      return 20
    }
    if (v > 500) {
      return 500
    }
    return v
  }

  func clipAdd(kind: String, content: String, hash: String): Unit {
    // 同 hash 旧条目：图片文件按 hash 命名复用；重复复制时保留置顶状态
    var keepPinned: Int64 = 0
    let s = db.stmt("SELECT pinned FROM clip_history WHERE hash=${q(hash)} LIMIT 1")
    if (s.step()) {
      keepPinned = s.int(0)
    }
    s.close()
    db.exec("DELETE FROM clip_history WHERE hash=${q(hash)}")
    db.exec("INSERT INTO clip_history(kind,content,hash,pinned,create_time) VALUES(${q(kind)},${q(content)},${q(hash)},${keepPinned},${q(nowLocalText())})")
    pruneClips()
  }

  /** 修剪：只淘汰超出上限的非置顶条目，置顶永久保留 */
  func pruneClips(): Unit {
    let cond = "pinned=0 AND id NOT IN (SELECT id FROM clip_history WHERE pinned=0 ORDER BY id DESC LIMIT ${clipMax()})"
    let s = db.stmt("SELECT kind,content FROM clip_history WHERE ${cond}")
    while (s.step()) {
      clipDropImage(s.text(0), s.text(1))
    }
    s.close()
    db.exec("DELETE FROM clip_history WHERE ${cond}")
  }

  func clipSetPinned(id: Int64, pinned: Bool): Unit {
    let v: Int64 = if (pinned) { 1 } else { 0 }
    db.exec("UPDATE clip_history SET pinned=${v} WHERE id=${id}")
  }

  func clipEntries(limit: Int64): ArrayList<ClipEntry> {
    let list = ArrayList<ClipEntry>()
    let today = runesSlice(nowLocalText(), 0, 10)
    let timeExpr = "CASE WHEN substr(create_time,1,10)=${q(today)} THEN substr(create_time,12,5) ELSE substr(create_time,6,5) END"
    let s = db.stmt("SELECT id,kind,content,pinned,${timeExpr} FROM clip_history ORDER BY pinned DESC, id DESC LIMIT ${limit}")
    while (s.step()) {
      let e = ClipEntry()
      e.id = s.int(0)
      e.kind = s.text(1)
      e.content = s.text(2)
      e.pinned = s.int(3) != 0
      e.timeText = s.text(4)
      list.add(e)
    }
    s.close()
    return list
  }

  func clipCount(): Int64 {
    let s = db.stmt("SELECT COUNT(*) FROM clip_history")
    var v: Int64 = 0
    if (s.step()) {
      v = s.int(0)
    }
    s.close()
    return v
  }

  func clipDelete(id: Int64): Unit {
    let s = db.stmt("SELECT kind,content FROM clip_history WHERE id=${id}")
    while (s.step()) {
      clipDropImage(s.text(0), s.text(1))
    }
    s.close()
    db.exec("DELETE FROM clip_history WHERE id=${id}")
  }

  func clipClear(): Unit {
    let s = db.stmt("SELECT kind,content FROM clip_history")
    while (s.step()) {
      clipDropImage(s.text(0), s.text(1))
    }
    s.close()
    db.exec("DELETE FROM clip_history")
  }

  /* ---------- 剪贴板片段 ---------- */

  func snippets(): ArrayList<ClipEntry> {
    let list = ArrayList<ClipEntry>()
    let s = db.stmt("SELECT id,name,content,create_time FROM clip_snippet ORDER BY id DESC")
    while (s.step()) {
      let e = ClipEntry()
      e.id = s.int(0)
      e.kind = "snippet"
      e.name = s.text(1)
      e.content = s.text(2)
      let t = s.text(3)
      e.timeText = if (t.toRuneArray().size >= 16) { runesSlice(t, 0, 16) } else { t }
      list.add(e)
    }
    s.close()
    return list
  }

  func snippetCount(): Int64 {
    let s = db.stmt("SELECT COUNT(*) FROM clip_snippet")
    var v: Int64 = 0
    if (s.step()) {
      v = s.int(0)
    }
    s.close()
    return v
  }

  func snippetAdd(name: String, content: String): Int64 {
    db.exec("INSERT INTO clip_snippet(name,content,create_time) VALUES(${q(name)},${q(content)},${q(nowLocalText())})")
    let id = db.lastId()
    // 片段上限 99 条，超出淘汰最早的
    db.exec("DELETE FROM clip_snippet WHERE id NOT IN (SELECT id FROM clip_snippet ORDER BY id DESC LIMIT 99)")
    return id
  }

  func snippetDelete(id: Int64): Unit {
    db.exec("DELETE FROM clip_snippet WHERE id=${id}")
  }

  func snippetClear(): Unit {
    db.exec("DELETE FROM clip_snippet")
  }

  /* ---------- 收纳记录（可撤销） ---------- */

  func deskBatchCreate(): Int64 {
    db.exec("INSERT INTO desk_batch(create_time) VALUES(${q(nowLocalText())})")
    let id = db.lastId()
    // 最多保留 50 批记录
    let s = db.stmt("SELECT id FROM desk_batch ORDER BY id DESC LIMIT 1 OFFSET 49")
    var cutoff: Int64 = -1
    if (s.step()) {
      cutoff = s.int(0)
    }
    s.close()
    if (cutoff >= 0) {
      db.exec("DELETE FROM desk_move WHERE batch < ${cutoff}")
      db.exec("DELETE FROM desk_batch WHERE id < ${cutoff}")
    }
    return id
  }

  func deskMoveAdd(batch: Int64, src: String, dst: String): Unit {
    db.exec("INSERT INTO desk_move(batch,src,dst) VALUES(${batch},${q(src)},${q(dst)})")
  }

  func deskLastBatch(): DeskBatchInfo {
    let info = DeskBatchInfo()
    let s = db.stmt("SELECT id,create_time,(SELECT COUNT(*) FROM desk_move WHERE batch=desk_batch.id) FROM desk_batch ORDER BY id DESC LIMIT 1")
    if (s.step()) {
      info.id = s.int(0)
      info.timeText = s.text(1)
      info.count = s.int(2)
    }
    s.close()
    return info
  }

  func deskBatchMoves(batch: Int64): ArrayList<DeskMove> {
    let list = ArrayList<DeskMove>()
    let s = db.stmt("SELECT id,batch,src,dst FROM desk_move WHERE batch=${batch} ORDER BY id")
    while (s.step()) {
      let m = DeskMove()
      m.id = s.int(0)
      m.batch = s.int(1)
      m.src = s.text(2)
      m.dst = s.text(3)
      list.add(m)
    }
    s.close()
    return list
  }

  func deskBatchRemove(batch: Int64): Unit {
    db.exec("DELETE FROM desk_move WHERE batch=${batch}")
    db.exec("DELETE FROM desk_batch WHERE id=${batch}")
  }
}

/** 图片条目 content = "路径\n宽x高"，取首行路径 */
func clipContentPath(content: String): String {
  let lines = splitText(content, r'\n')
  if (lines.size > 0) {
    return lines[0].trimAscii()
  }
  return content
}

func clipDropImage(kind: String, content: String): Unit {
  if (kind != "image") {
    return
  }
  let path = clipContentPath(content)
  if (!path.isEmpty() && pathExists(path)) {
    // 先释放 GDI+ 缓存句柄，否则文件被占用删不掉
    dropImageCache(path)
    deleteTree(path)
  }
}