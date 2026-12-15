import QtQuick
import Quickshell
import Quickshell.Io

// Everything the app menu knows: the desktop entries, their categories,
// search, launching, and the persisted favourites / hidden / launch history
// (~/.local/state/quickshell/appmenu.json).
Scope {
  id: root

  property string statePath: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state"))
                             + "/quickshell/appmenu.json"
  property string terminal: "kitty"
  readonly property string home: Quickshell.env("HOME")

  // ---- persisted state -------------------------------------------------
  property var favorites: []     // desktop ids, in the user's order
  property var hidden: []        // desktop ids
  property var launches: ({})    // id -> { n: count, t: last launch (ms) }

  // ---- categories --------------------------------------------------------
  // Freedesktop main categories folded into menu sections, in sidebar order.
  readonly property var sections: [
    { key: "Development", label: "Development", glyph: 0xF0169, cats: ["Development"] },
    { key: "Internet",    label: "Internet",    glyph: 0xF059F, cats: ["Network"] },
    { key: "Multimedia",  label: "Multimedia",  glyph: 0xF075A, cats: ["AudioVideo", "Audio", "Video"] },
    { key: "Graphics",    label: "Graphics",    glyph: 0xF02E9, cats: ["Graphics"] },
    { key: "Office",      label: "Office",      glyph: 0xF0219, cats: ["Office"] },
    { key: "Education",   label: "Education",   glyph: 0xF0474, cats: ["Education", "Science"] },
    { key: "Games",       label: "Games",       glyph: 0xF0297, cats: ["Game"] },
    { key: "Settings",    label: "Settings",    glyph: 0xF0493, cats: ["Settings"] },
    { key: "System",      label: "System",      glyph: 0xF0379, cats: ["System"] },
    { key: "Utilities",   label: "Utilities",   glyph: 0xF1064, cats: ["Utility"] },
    { key: "Other",       label: "Other",       glyph: 0xF03D6, cats: [] }
  ]

  function sectionOf(entry) {
    const cats = entry.categories ?? []
    for (const s of sections)
      if (s.cats.some(c => cats.indexOf(c) >= 0)) return s.key
    return "Other"
  }

  // ---- entries -------------------------------------------------------------
  // Every displayable app, A–Z, hidden ones included (they're filtered per view).
  readonly property var allEntries: {
    const seen = {}
    const out = []
    for (const e of DesktopEntries.applications.values) {
      if (!e || e.noDisplay || !e.name || seen[e.id]) continue
      seen[e.id] = true
      out.push(e)
    }
    out.sort((a, b) => a.name.localeCompare(b.name, undefined, { sensitivity: "base" }))
    return out
  }
  readonly property var byId: {
    const m = {}
    for (const e of allEntries) m[e.id] = e
    return m
  }
  readonly property var apps: allEntries.filter(e => hidden.indexOf(e.id) < 0)
  readonly property var sectionMap: {
    const m = {}
    for (const e of apps) {
      const k = sectionOf(e)
      if (!m[k]) m[k] = []
      m[k].push(e)
    }
    return m
  }
  readonly property var favoriteEntries: favorites.map(id => byId[id]).filter(e => !!e)
  readonly property var hiddenEntries: allEntries.filter(e => hidden.indexOf(e.id) >= 0)
  readonly property var recentEntries: Object.keys(launches)
    .filter(id => byId[id] && hidden.indexOf(id) < 0)
    .sort((a, b) => launches[b].t - launches[a].t)
    .slice(0, 24)
    .map(id => byId[id])

  // Sidebar model: fixed views first, then the sections that have apps.
  readonly property var views: {
    const v = [
      { key: "favorites", label: "Favorites", glyph: 0xF04CE, count: favoriteEntries.length },
      { key: "recent",    label: "Recent",    glyph: 0xF02DA, count: recentEntries.length },
      { key: "all",       label: "All apps",  glyph: 0xF003B, count: apps.length }
    ]
    for (const s of sections) {
      const n = (sectionMap[s.key] ?? []).length
      if (n > 0) v.push({ key: s.key, label: s.label, glyph: s.glyph, count: n, section: true })
    }
    if (hiddenEntries.length > 0)
      v.push({ key: "hidden", label: "Hidden", glyph: 0xF0209, count: hiddenEntries.length })
    return v
  }

  function entriesFor(key) {
    switch (key) {
    case "favorites": return favoriteEntries
    case "recent": return recentEntries
    case "all": return apps
    case "hidden": return hiddenEntries
    default: return sectionMap[key] ?? []
    }
  }

  function description(e) {
    if (!e) return ""
    if (e.comment && e.comment !== e.name) return e.comment
    if (e.genericName && e.genericName !== e.name) return e.genericName
    return ""
  }

  function iconSource(e) {
    const icon = e?.icon ?? ""
    if (icon === "") return ""
    if (icon.startsWith("/")) return "file://" + icon
    return Quickshell.iconPath(icon, true)
  }

  // ---- search ----------------------------------------------------------------
  function isSep(ch) { return ch === " " || ch === "-" || ch === "_" || ch === "." || ch === "/" }

  // 0 = no match. Prefix > word start > substring > fuzzy subsequence.
  function matchScore(q, s, fuzzy) {
    if (!s) return 0
    const i = s.indexOf(q)
    if (i === 0) return 100 - Math.min(20, (s.length - q.length) * 0.5)
    if (i > 0) return (isSep(s[i - 1]) ? 85 : 60) - Math.min(15, i * 0.5)
    if (!fuzzy || q.length < 2) return 0
    let pos = 0, prev = -2, first = -1, pts = 0
    for (let k = 0; k < q.length; k++) {
      const at = s.indexOf(q[k], pos)
      if (at < 0) return 0
      if (first < 0) first = at
      pts += at === prev + 1 ? 3 : (at === 0 || isSep(s[at - 1])) ? 2 : 0.5
      prev = at
      pos = at + 1
    }
    // Letters scattered across a long string are noise, not a match.
    if (prev - first > Math.max(6, 2 * q.length)) return 0
    return 15 + 30 * pts / (3 * q.length) - Math.min(10, first * 0.3)
  }

  function haystack(e) {
    const exec = (e.command ?? [])[0] ?? ""
    return {
      name: e.name.toLowerCase(),
      generic: (e.genericName ?? "").toLowerCase(),
      keywords: (e.keywords ?? []).join(" ").toLowerCase(),
      exec: exec.substring(exec.lastIndexOf("/") + 1).toLowerCase(),
      id: e.id.toLowerCase(),
      comment: (e.comment ?? "").toLowerCase()
    }
  }

  function search(query, includeHidden) {
    const terms = query.toLowerCase().trim().split(/\s+/).filter(t => t !== "")
    if (terms.length === 0) return []
    const pool = includeHidden ? allEntries : apps
    const out = []
    for (const e of pool) {
      const h = haystack(e)
      let total = 0
      for (const t of terms) {
        const s = Math.max(
          matchScore(t, h.name, true),
          0.75 * matchScore(t, h.generic, true),
          0.7 * matchScore(t, h.keywords, false),
          0.65 * matchScore(t, h.exec, true),
          0.6 * matchScore(t, h.id, false),
          0.35 * matchScore(t, h.comment, false))
        if (s <= 0) { total = 0; break }
        total += s
      }
      if (total <= 0) continue
      const n = launches[e.id]?.n ?? 0
      total += Math.min(15, 4 * Math.log2(1 + n)) + (isFavorite(e.id) ? 6 : 0)
      out.push({ e: e, s: total })
    }
    out.sort((a, b) => b.s - a.s || a.e.name.localeCompare(b.e.name))
    return out.map(r => r.e)
  }

  // ---- favourites / hidden / history -----------------------------------------
  function isFavorite(id) { return favorites.indexOf(id) >= 0 }
  function isHidden(id) { return hidden.indexOf(id) >= 0 }

  function toggleFavorite(id) {
    favorites = isFavorite(id) ? favorites.filter(x => x !== id) : favorites.concat([id])
    save()
  }
  function moveFavorite(id, delta) {
    const i = favorites.indexOf(id)
    const j = i + delta
    if (i < 0 || j < 0 || j >= favorites.length) return
    const f = favorites.slice()
    f.splice(j, 0, f.splice(i, 1)[0])
    favorites = f
    save()
  }
  // New favourites order from the grid; keeps pins of apps that are
  // currently uninstalled (not in `ids`) at the end.
  function setFavoriteOrder(ids) {
    const rest = favorites.filter(x => ids.indexOf(x) < 0)
    const next = ids.filter(x => favorites.indexOf(x) >= 0).concat(rest)
    if (JSON.stringify(next) === JSON.stringify(favorites)) return
    favorites = next
    save()
  }
  function toggleHidden(id) {
    hidden = isHidden(id) ? hidden.filter(x => x !== id) : hidden.concat([id])
    save()
  }
  function forgetRecent(id) {
    const l = Object.assign({}, launches)
    delete l[id]
    launches = l
    save()
  }
  function recordLaunch(id) {
    const l = Object.assign({}, launches)
    l[id] = { n: (l[id]?.n ?? 0) + 1, t: Date.now() }
    launches = l
    save()
  }

  // ---- launching -------------------------------------------------------------
  // `action` is an optional DesktopAction of `entry`.
  function launch(entry, action) {
    if (!entry) return
    let cmd = (action ?? entry).command ?? []
    if (cmd.length === 0) return
    if (entry.runInTerminal) cmd = [terminal].concat(cmd)
    Quickshell.execDetached({
      command: cmd,
      workingDirectory: entry.workingDirectory || home
    })
    recordLaunch(entry.id)
  }

  // Shell snippet that sets $f to the .desktop file of desktop id $1.
  readonly property string findDesktopFile: `
id="$1"; f=""
for d in "\${XDG_DATA_HOME:-$HOME/.local/share}" $(printf %s "\${XDG_DATA_DIRS:-/usr/local/share:/usr/share}" | tr : ' '); do
  [ -f "$d/applications/$id.desktop" ] && { f="$d/applications/$id.desktop"; break; }
  [ -d "$d/applications" ] || continue
  g=$(cd "$d/applications" && find -L . -name '*.desktop' | sed 's|^\\./||' | while read -r p; do
        [ "$(printf %s "\${p%.desktop}" | tr / -)" = "$id" ] && { echo "$d/applications/$p"; break; }; done)
  [ -n "$g" ] && { f="$g"; break; }
done
[ -n "$f" ] || { notify-send -a "App menu" "Desktop file not found" "$id"; exit 1; }
`

  function showDesktopFile(entry) {
    Quickshell.execDetached(["sh", "-c", findDesktopFile + `
gdbus call --session --dest org.freedesktop.FileManager1 --object-path /org/freedesktop/FileManager1 \\
  --method org.freedesktop.FileManager1.ShowItems "['file://$f']" "" >/dev/null 2>&1 || xdg-open "$(dirname "$f")"
`, "sh", entry.id])
  }

  // Copies system entries to ~/.local/share/applications first, so the edit
  // overrides the packaged file instead of being lost on the next update.
  function editDesktopFile(entry) {
    Quickshell.execDetached(["sh", "-c", findDesktopFile + `
local_dir="\${XDG_DATA_HOME:-$HOME/.local/share}/applications"
case "$f" in "$local_dir"/*) ;; *) mkdir -p "$local_dir"; cp -n "$f" "$local_dir/$id.desktop"; f="$local_dir/$id.desktop" ;; esac
exec ${terminal} sh -c '\${EDITOR:-\${VISUAL:-vim}} "$1"' sh "$f"
`, "sh", entry.id])
  }

  // ---- persistence -------------------------------------------------------------
  property bool loaded: false

  function save() {
    if (!loaded) return
    store.setText(JSON.stringify({ favorites: favorites, hidden: hidden, launches: launches }, null, 2) + "\n")
  }

  function apply(text) {
    try {
      const j = JSON.parse(text || "{}")
      favorites = Array.isArray(j.favorites) ? j.favorites : []
      hidden = Array.isArray(j.hidden) ? j.hidden : []
      launches = (j.launches && typeof j.launches === "object") ? j.launches : {}
    } catch (err) {
      console.warn("appmenu: can't parse", statePath, err)
    }
    loaded = true
  }

  FileView {
    id: store
    path: root.statePath
    printErrors: false
    atomicWrites: true
    watchChanges: true
    onFileChanged: reload()
    onLoaded: root.apply(text())
    onLoadFailed: root.loaded = true   // first run: no file yet
  }
}
