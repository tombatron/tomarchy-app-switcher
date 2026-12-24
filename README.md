# Tomarchy App Switcher

A macOS-style Alt+Tab for [Omarchy](https://omarchy.org). Switch between apps, then press Down to pick one of an app's windows.

![The switcher, with three terminal windows listed under the app row](preview.png)

It is a plugin for the Omarchy shell, so it follows your theme and font. A quick tap of Alt+Tab goes straight back to the previous app without showing anything.

## Install

You need a version of Omarchy that has shell plugins and configures Hyprland in Lua. It is developed on Omarchy 4.6, and needs nothing beyond what Omarchy ships.

1. Add the plugin:

   ```bash
   omarchy plugin add https://github.com/tombatron/tomarchy-app-switcher.git --enable
   ```

2. Add this line to the end of `~/.config/hypr/bindings.lua`, which puts the switcher on Alt+Tab:

   ```lua
   pcall(dofile, os.getenv("HOME") .. "/.config/omarchy/plugins/tombatron.app-switcher/hypr/bindings.lua")
   ```

3. Run `hyprctl reload`.

This replaces Omarchy's own Alt+Tab and Alt+Shift+Tab, which step through windows.

## Keys

Hold Alt throughout, and let go to switch.

| Key | Action |
|-----|--------|
| Tab, Right | Next app |
| Shift+Tab, Left | Previous app |
| Down | Open the app's windows, then move down the list |
| Up | Move up the list, and out of it from the top |
| Enter | Switch now |
| Escape | Cancel |

The mouse works too: click an app or a window to switch to it, or click outside to cancel.

Apps and windows are listed by when you last used them, across all workspaces. A number on an app's icon is how many windows it has. Picking a minimized window restores it to the current workspace.

## Update

```bash
omarchy plugin update tombatron.app-switcher
omarchy restart shell
```

The restart matters: the shell can keep running parts of the old version without it.

## Remove

```bash
omarchy plugin remove tombatron.app-switcher
hyprctl reload
```

Alt+Tab goes back to Omarchy's default, and you can delete the line from `bindings.lua`. If you only disable the plugin, delete the line as well, or Alt+Tab will do nothing.

## Translations

The few words it shows are in `i18n/en.json`. To add a language, add a file named for its Omarchy language code, such as `da.json`.

## License

[MIT](LICENSE)
