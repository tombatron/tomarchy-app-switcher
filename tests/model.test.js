const test = require("node:test")
const assert = require("node:assert")
const M = require("../SwitcherModel.js")

const win = (address, key) => ({ address, key })

test("addresses gain their prefix, and anything else is refused", () => {
  assert.equal(M.normalizeAddress("55AF"), "0x55af")
  assert.equal(M.normalizeAddress("0x55af"), "0x55af")
  for (const bad of ["", null, "0x0", '0x1" })', "zz"]) assert.equal(M.normalizeAddress(bad), "")
})

test("focusing a window moves it to the front once", () => {
  assert.deepEqual(M.touch(["a", "b", "c"], "c"), ["c", "a", "b"])
})

test("reconcile drops closed windows and appends new ones by focus history", () => {
  const open = [
    { address: "x", focusHistory: 5 },
    { address: "b", focusHistory: 9 },
    { address: "y", focusHistory: 2 }
  ]
  assert.deepEqual(M.reconcile(["a", "b"], open), ["b", "y", "x"])
})

test("apps and their windows are ordered by last use", () => {
  const apps = M.groupApps([win("1", "web"), win("2", "term"), win("3", "web")], ["3", "2", "1"])
  assert.deepEqual(apps.map(a => a.key), ["web", "term"])
  assert.deepEqual(apps[0].windows.map(w => w.address), ["3", "1"])
})

test("app names that match object members still group", () => {
  assert.equal(M.groupApps([win("1", "constructor")], ["1"]).length, 1)
})

test("opening skips the app in use, in either direction", () => {
  const apps = M.groupApps([win("1", "a"), win("2", "b"), win("3", "c")], ["1", "2", "3"])
  assert.equal(M.initialApp(apps, "1", 1), 1)
  assert.equal(M.initialApp(apps, "1", -1), 2)
  assert.equal(M.initialApp(apps, "", 1), 0)
  assert.equal(M.initialApp([apps[0]], "1", 1), 0)
  assert.equal(M.initialApp([], "", 1), 0)
})

test("Down skips the focused window", () => {
  const app = { windows: [win("1", "a"), win("2", "a")] }
  assert.equal(M.firstWindow(app, "1"), 1)
  assert.equal(M.firstWindow(app, "9"), 0)
  assert.equal(M.firstWindow({ windows: [win("1", "a")] }, "1"), 0)
})

test("terminal and web app windows find their entry", () => {
  const terminals = [
    { id: "btop", execString: "btop", program: "/usr/bin/btop", runInTerminal: true },
    { id: "notes", execString: "foot --app-id=my.notes vim", program: "foot", runInTerminal: false }
  ]
  assert.equal(M.terminalEntryId("org.omarchy.btop", terminals), "btop")
  assert.equal(M.terminalEntryId("my.notes", terminals), "notes")
  assert.equal(M.terminalEntryId("other", terminals), "")
  const web = [{ id: "HEY", startupClass: "chrome-app.hey.com__-Default" }]
  assert.equal(M.webAppEntryId("chrome-app.hey.com__topics_1-Default", web), "HEY")
  assert.equal(M.webAppEntryId("brave-app.hey.com__-Default", web), "HEY")
  assert.equal(M.webAppEntryId("msedge-app.hey.com__-Default", web), "HEY")
  assert.equal(M.webAppEntryId("brave-hey.com__-Default", web), "")
  assert.equal(M.webAppEntryId("brave-origin", web), "")
  assert.equal(M.webAppEntryId("firefox", web), "")
  assert.equal(M.fallbackName("brave-example.com__-Default"), "example.com")
  assert.equal(M.fallbackName("com.mitchellh.ghostty"), "Ghostty")
})
