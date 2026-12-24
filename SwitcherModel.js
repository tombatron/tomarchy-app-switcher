// Everything the switcher decides that does not need Quickshell: the order of
// windows by last use, how they group into apps, and where the selection goes.

var MINIMIZED_WORKSPACE = "special:minimized"

// Hyprland's events leave the 0x off an address that its commands expect.
function normalizeAddress(value) {
  var address = String(value || "").trim().toLowerCase()
  if (address.indexOf("0x") === 0) address = address.slice(2)
  return /^[0-9a-f]+$/.test(address) && !/^0+$/.test(address) ? "0x" + address : ""
}

// The order with an address moved to the front.
function touch(order, address) {
  return [address].concat(order.filter(function(other) { return other !== address }))
}

// Drops closed windows, and puts windows the order has not seen at the end by
// Hyprland's own focus history. Windows are { address, focusHistory }.
function reconcile(order, windows) {
  var open = {}
  windows.forEach(function(window) { open[window.address] = true })
  var known = {}
  var result = order.filter(function(address) {
    known[address] = true
    return open[address] === true
  })
  var added = windows.filter(function(window) { return !known[window.address] })
  added.sort(function(a, b) { return a.focusHistory - b.focusHistory })
  return result.concat(added.map(function(window) { return window.address }))
}

// Groups windows into apps, both most recently used first. Windows are
// { address, key, ... } where key is the app they belong to.
function groupApps(windows, order) {
  var rank = {}
  order.forEach(function(address, index) { rank[address] = index })
  function rankOf(window) {
    return rank[window.address] === undefined ? order.length : rank[window.address]
  }

  var sorted = windows.slice().sort(function(a, b) { return rankOf(a) - rankOf(b) })
  var apps = []
  var byKey = Object.create(null)
  sorted.forEach(function(window) {
    if (!byKey[window.key]) {
      byKey[window.key] = { key: window.key, windows: [] }
      apps.push(byKey[window.key])
    }
    byKey[window.key].windows.push(window)
  })
  return apps
}

function wrap(index, count) {
  return count > 0 ? ((index % count) + count) % count : 0
}

// The app selected when the switcher opens. The first app is the one in use,
// so going forward starts at the second, unless no window has the focus.
function initialApp(apps, activeAddress, delta) {
  if (apps.length === 0) return 0
  var firstInUse = !!activeAddress && apps[0].windows[0].address === activeAddress
  if (delta > 0 && !firstInUse) return 0
  return wrap(delta, apps.length)
}

// The window Down lands on. For the app in use that is the one after the
// focused window, since the focused one is where the user already is.
function firstWindow(app, activeAddress) {
  return app.windows.length > 1 && app.windows[0].address === activeAddress ? 1 : 0
}

// A terminal app's window carries an app id that no desktop entry names as its
// class. The entry whose command passes that app id claims it, or the terminal
// entry for the command Omarchy names the window after (org.omarchy.btop).
// Entries are { id, execString, program, runInTerminal }.
function terminalEntryId(appId, entries) {
  var prefix = "org.omarchy."
  var flag = "--app-id=" + appId
  for (var i = 0; i < entries.length; i++) {
    if (entries[i].execString.split(/\s+/).indexOf(flag) >= 0) return entries[i].id
  }
  if (appId.indexOf(prefix) !== 0) return ""
  for (var j = 0; j < entries.length; j++) {
    var program = entries[j].program.split("/").pop()
    if (entries[j].runInTerminal && program === appId.slice(prefix.length)) return entries[j].id
  }
  return ""
}

// The site in a web app's window name, up to the "__" that ends its host. Each
// Chromium browser puts its own name in front (chrome-, brave-, msedge-).
function webAppSite(appId) {
  var match = /^[a-z]+-([^_]+)__/.exec(appId)
  return match ? match[1] : ""
}

// A web app's window is named after the address it opened at, so the entry for
// the same site claims it. Omarchy writes its entries for chrome-, whichever
// browser opens them. Entries are { id, startupClass }.
function webAppEntryId(appId, entries) {
  var site = webAppSite(appId)
  if (!site) return ""
  for (var i = 0; i < entries.length; i++) {
    if (webAppSite(entries[i].startupClass) === site) return entries[i].id
  }
  return ""
}

// A readable name for an app without a desktop entry.
function fallbackName(appId) {
  var site = webAppSite(appId)
  if (site) return site
  var name = appId.split(".").pop() || appId
  return name.charAt(0).toUpperCase() + name.slice(1)
}

if (typeof module !== "undefined") {
  module.exports = {
    MINIMIZED_WORKSPACE: MINIMIZED_WORKSPACE,
    normalizeAddress: normalizeAddress,
    touch: touch,
    reconcile: reconcile,
    groupApps: groupApps,
    wrap: wrap,
    initialApp: initialApp,
    firstWindow: firstWindow,
    terminalEntryId: terminalEntryId,
    webAppSite: webAppSite,
    webAppEntryId: webAppEntryId,
    fallbackName: fallbackName
  }
}
