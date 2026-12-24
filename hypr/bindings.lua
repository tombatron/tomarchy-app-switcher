-- Key bindings for Tomarchy App Switcher. Load them from
-- ~/.config/hypr/bindings.lua with:
--
--   pcall(dofile, os.getenv("HOME") .. "/.config/omarchy/plugins/tombatron.app-switcher/hypr/bindings.lua")
--
-- Each one goes straight to the shell as a Hyprland global shortcut, so a
-- keypress starts no process.

local function shortcut(name)
  return hl.dsp.global("tomarchy:app-switcher-" .. name)
end

-- These replace Omarchy's own Alt + Tab, which steps through the workspace's
-- windows.
o.rebind("ALT + TAB", "Switch app", shortcut("next"), { repeating = true })
o.rebind("ALT + SHIFT + TAB", "Switch app back", shortcut("previous"), { repeating = true })

-- Letting go of Alt picks the selection. Hyprland skips a plain release bind
-- once another key was used during the hold, so these are transparent, and
-- they are non-consuming so apps still see Alt.
for _, key in ipairs({ "ALT_L", "ALT_R" }) do
  hl.bind("ALT + " .. key, shortcut("commit"), {
    release = true,
    transparent = true,
    ignore_mods = true,
    non_consuming = true,
  })
end

-- Appear at once, without Hyprland's fade.
hl.layer_rule({ match = { namespace = "^tomarchy-app-switcher$" }, no_anim = true, animation = "none" })
