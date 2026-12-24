# Tomarchy App Switcher

An Omarchy shell plugin (Quickshell QML), id `tombatron.app-switcher`. README.md covers what it does and its keys.

- `Service.qml`: last-used order, selection, focusing, global shortcuts, IPC
- `SwitcherPanel.qml`: the overlay, its keys and mouse
- `SwitcherModel.js`: pure logic, tested by `tests/model.test.js`
- `hypr/bindings.lua`: Hyprland bindings, which users load from their own config

## Working on it

- Run from a checkout by linking it to `~/.config/omarchy/plugins/tombatron.app-switcher`.
- Run `omarchy restart shell` after editing. The hot reload picks up `Service.qml` but keeps `SwitcherPanel.qml` cached.
- Check with `node --test tests/` and `omarchy plugin validate .`
- Drive it without a keyboard: `omarchy-shell tombatron.app-switcher next|previous|down|up|commit|cancel|status`

## Things that are easy to break

- The focus is sent only after Hyprland announces `closelayer`. Sent sooner, Hyprland gives the focus back to the old window as the panel closes.
- Focus events are ignored while the panel is up or a switch is pending, or they scramble the last-used order.
- Letting go of Alt arrives two ways: the release binding covers a quick tap, before the panel has the keyboard, and `Keys.onReleased` covers the rest. `commit()` must stay safe to call twice.
- Window titles are untrusted. Show them only in `Text.PlainText`, and put nothing but a normalized address into a dispatched command.
