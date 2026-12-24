import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.Commons as Commons
import "SwitcherModel.js" as Model

// Keeps track of which windows were used last, and turns that into a choice of
// app and window while Alt is held. It is a service rather than an overlay so
// that its shortcuts exist, and the order is known, before the first Alt+Tab.
Item {
  id: root

  property var shell: null
  property var manifest: null

  // Window addresses, most recently focused first.
  property var order: []
  property string activeAddress: ""

  // Switching starts on the first Alt+Tab, but the panel waits a moment, so a
  // quick tap goes straight to the previous app without flashing it.
  property bool switching: false
  property bool shown: false

  // Taken when switching starts, so nothing moves under the user's selection.
  property var apps: []
  property int appIndex: 0
  // The window picked in the app's list, or -1 while the list is closed.
  property int windowIndex: -1
  readonly property var currentApp: apps[appIndex] || null

  // The window to focus once the panel is gone and has given the keyboard back.
  property var pendingWindow: null

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  // ---------------------------------------------------------------- windows

  readonly property var terminalEntries: DesktopEntries.applications.values.filter(function(entry) {
    return entry.runInTerminal || String(entry.execString || "").indexOf("--app-id=") >= 0
  }).map(function(entry) {
    return {
      id: entry.id,
      execString: String(entry.execString || ""),
      program: String((entry.command || [])[0] || ""),
      runInTerminal: entry.runInTerminal
    }
  })

  readonly property var webAppEntries: DesktopEntries.applications.values.filter(function(entry) {
    return String(entry.startupClass || "").indexOf("chrome-") === 0
  }).map(function(entry) {
    return { id: entry.id, startupClass: String(entry.startupClass) }
  })

  function entryFor(appId) {
    var id = Model.terminalEntryId(appId, root.terminalEntries) || Model.webAppEntryId(appId, root.webAppEntries)
    return (id && DesktopEntries.byId(id)) || DesktopEntries.heuristicLookup(appId)
  }

  function iconFor(entry, appId) {
    var names = [entry ? String(entry.icon || "") : "", appId, appId.split(".").pop()]
    if (appId.indexOf("org.omarchy.") === 0) names.push("omarchy")
    names.push("application-x-executable")
    for (var i = 0; i < names.length; i++) {
      if (!names[i]) continue
      if (names[i].charAt(0) === "/") return Commons.Util.fileUrl(names[i])
      var path = Quickshell.iconPath(names[i], true)
      if (path) return path
    }
    return ""
  }

  function openWindows() {
    var windows = []
    var toplevels = Hyprland.toplevels.values
    for (var i = 0; i < toplevels.length; i++) {
      var toplevel = toplevels[i]
      var ipc = toplevel.lastIpcObject || {}
      var address = Model.normalizeAddress(toplevel.address)
      var appId = String((toplevel.wayland && toplevel.wayland.appId) || ipc.class || "")
      if (!address || !appId) continue
      windows.push({
        address: address,
        appId: appId,
        title: String(toplevel.title || ""),
        workspace: toplevel.workspace ? String(toplevel.workspace.name) : "",
        focusHistory: ipc.focusHistoryID >= 0 ? ipc.focusHistoryID : 9999
      })
    }
    return windows
  }

  function collectApps() {
    var windows = root.openWindows()
    root.order = Model.reconcile(root.order, windows)
    var entries = {}
    windows.forEach(function(window) {
      var entry = root.entryFor(window.appId)
      window.key = entry ? entry.id : window.appId
      entries[window.key] = entry
    })
    return Model.groupApps(windows, root.order).map(function(app) {
      var entry = entries[app.key]
      var appId = app.windows[0].appId
      app.name = entry && entry.name ? String(entry.name) : Model.fallbackName(appId)
      app.icon = root.iconFor(entry, appId)
      return app
    })
  }

  function windowPlace(window) {
    if (window.workspace === Model.MINIMIZED_WORKSPACE) return strings.t("minimized")
    if (window.workspace.indexOf("special:") === 0) return window.workspace.slice("special:".length)
    return strings.t("workspace").arg(window.workspace)
  }

  function windowTitle(window) {
    return window.title || strings.t("untitled")
  }

  // -------------------------------------------------------------- selection

  function step(delta) {
    if (root.switching) {
      root.selectApp(root.appIndex + delta)
      return
    }
    root.finishPending()
    root.apps = root.collectApps()
    if (root.apps.length === 0) return
    root.appIndex = Model.initialApp(root.apps, root.activeAddress, delta)
    root.windowIndex = -1
    root.switching = true
    showDelay.restart()
  }

  function selectApp(index) {
    root.appIndex = Model.wrap(index, root.apps.length)
    root.windowIndex = -1
  }

  function stepWindow(delta) {
    if (!root.switching || !root.currentApp) return
    if (root.windowIndex < 0) {
      if (delta > 0) root.windowIndex = Model.firstWindow(root.currentApp, root.activeAddress)
    } else if (root.windowIndex + delta < 0) {
      root.windowIndex = -1
    } else {
      root.windowIndex = Model.wrap(root.windowIndex + delta, root.currentApp.windows.length)
    }
  }

  function commit() {
    if (!root.switching) return
    var app = root.currentApp
    var window = app ? app.windows[Math.max(0, root.windowIndex)] : null
    var wasShown = root.shown
    root.cancel()
    if (!window) return
    root.pendingWindow = window
    // Hyprland gives the focus back to the old window as the panel goes, which
    // would undo a focus sent any sooner.
    if (wasShown) closeFallback.restart()
    else root.finishPending()
  }

  function cancel() {
    showDelay.stop()
    root.switching = false
    root.shown = false
  }

  function finishPending() {
    closeFallback.stop()
    var window = root.pendingWindow
    root.pendingWindow = null
    if (window) root.focusWindow(window)
  }

  function focusWindow(window) {
    var target = "window = \"address:" + window.address + "\""
    if (window.workspace === Model.MINIMIZED_WORKSPACE) {
      var monitor = Hyprland.focusedMonitor
      var workspace = monitor && monitor.activeWorkspace ? monitor.activeWorkspace.id : -1
      if (workspace >= 1) Hyprland.dispatch("hl.dsp.window.move({ workspace = \"" + workspace + "\", " + target + " })")
    }
    Hyprland.dispatch("hl.dsp.focus({ " + target + " })")
    // A floating window can be focused and still lie behind another.
    Hyprland.dispatch("function() local window = hl.get_window(\"address:" + window.address + "\") "
      + "if window and window.floating then hl.dispatch(hl.dsp.window.alter_zorder({ mode = \"top\", window = window })) end end")
    root.noteFocus(window.address)
  }

  function noteFocus(address) {
    root.activeAddress = address
    if (address) root.order = Model.touch(root.order, address)
  }

  Timer {
    id: showDelay
    interval: 90
    onTriggered: root.shown = root.switching
  }

  // In case the panel's closing is never announced.
  Timer {
    id: closeFallback
    interval: 200
    onTriggered: root.finishPending()
  }

  Connections {
    target: Hyprland

    function onRawEvent(event) {
      if (event.name === "activewindowv2") {
        // Focus moves by itself while the panel comes and goes.
        if (!root.shown && !root.pendingWindow) root.noteFocus(Model.normalizeAddress(event.data))
      } else if (event.name === "closelayer" && event.data === "tomarchy-app-switcher") {
        root.finishPending()
      }
    }
  }

  // The focus history as Hyprland has it, for windows older than this plugin.
  Component.onCompleted: {
    Hyprland.refreshToplevels()
    seedOrder.start()
  }

  Timer {
    id: seedOrder
    interval: 500
    onTriggered: {
      var windows = root.openWindows()
      root.order = Model.reconcile(root.order, windows)
      if (root.activeAddress) return
      var focused = windows.filter(function(window) { return window.focusHistory === 0 })[0]
      if (focused) root.noteFocus(focused.address)
    }
  }

  // ------------------------------------------------------------------ input

  GlobalShortcut {
    appid: "tomarchy"
    name: "app-switcher-next"
    description: "Switch to the next app"
    onPressed: root.step(1)
  }

  GlobalShortcut {
    appid: "tomarchy"
    name: "app-switcher-previous"
    description: "Switch to the previous app"
    onPressed: root.step(-1)
  }

  // Bound to a key's release, which Hyprland may report as either.
  GlobalShortcut {
    appid: "tomarchy"
    name: "app-switcher-commit"
    description: "Focus the selected app"
    onPressed: root.commit()
    onReleased: root.commit()
  }

  IpcHandler {
    target: "tombatron.app-switcher"

    function next(): void { root.step(1) }
    function previous(): void { root.step(-1) }
    function down(): void { root.stepWindow(1) }
    function up(): void { root.stepWindow(-1) }
    function commit(): void { root.commit() }
    function cancel(): void { root.cancel() }
    function status(): string {
      return JSON.stringify({
        switching: root.switching,
        shown: root.shown,
        active: root.activeAddress,
        app: root.appIndex,
        window: root.windowIndex,
        apps: (root.switching ? root.apps : root.collectApps()).map(function(app) {
          return { name: app.name, icon: app.icon, windows: app.windows.map(function(window) { return window.address }) }
        })
      })
    }
  }

  SwitcherPanel { switcher: root }
}
