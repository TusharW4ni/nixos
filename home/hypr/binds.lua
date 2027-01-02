-- Hyprland keybindings, gestures, and modal submaps (window / workspace).
-- Every bind carries a description so `hub keys` (Super+/) lists them live.
local ws = require("workspaces")
local mod = "SUPER"
local run = hl.dsp.exec_cmd
local hjkl = { { "H", "left" }, { "J", "down" }, { "K", "up" }, { "L", "right" } }
local keypad = { [0] = 90, 87, 88, 89, 83, 84, 85, 79, 80, 81 } -- KP_0-9 keycodes

local function bind(keys, dispatcher, description, opts)
  opts = opts or {}
  opts.description = description
  hl.bind(keys, dispatcher, opts)
end

-- Apps & windows
bind(mod .. " + Q", run("ghostty"), "Terminal")
bind("ALT + SPACE", run("vicinae toggle"), "Vicinae launcher (apps, calc, f files, v clipboard, c Claude)")
bind(mod .. " + SPACE", run("switchblade --toggle"), "Switchblade launcher")
bind(mod .. " + SHIFT + V", run("switchblade ctl mode clipboard --reveal"), "Clipboard history (Switchblade)")
bind(mod .. " + C", hl.dsp.window.close(), "Close window")
bind(mod .. " + G", hl.dsp.group.toggle(), "Group / ungroup window (tabs)")

-- Focus (universal so window mode can retarget)
for _, step in ipairs({ { "ALT + TAB", true, "Next" }, { "ALT + SHIFT + TAB", false, "Previous" } }) do
  bind(step[1], function()
    hl.dispatch(hl.dsp.window.cycle_next({ next = step[2] }))
    hl.dispatch(hl.dsp.window.bring_to_top())
  end, step[3] .. " window in this workspace", { submap_universal = true })
end
for _, d in ipairs(hjkl) do
  bind(mod .. " + " .. d[1], hl.dsp.focus({ direction = d[2] }), "Focus " .. d[2], { submap_universal = true })
end

-- Workspace grid & line navigation
for n = 0, 9 do
  local label = n == 0 and "`" or tostring(n)
  local slot = n == 0 and 10 or n
  for _, key in ipairs({ n == 0 and "grave" or tostring(n), "code:" .. keypad[n] }) do
    bind(mod .. " + " .. key, function()
      hl.dispatch(hl.dsp.focus({ workspace = ws.current_group() * 10 + slot }))
    end, "Go to slot " .. label .. " in this group")
    bind(mod .. " + CTRL + " .. key, function()
      hl.dispatch(hl.dsp.focus({ workspace = ws.group_target(n) }))
    end, "Switch to workspace group " .. label)
  end
end
bind(mod .. " + TAB", hl.dsp.focus({ workspace = "previous" }), "Previous workspace (toggle)")
bind(mod .. " + bracketleft", ws.cycle(-1), "Previous workspace in the line (all open, left monitor first, loops)")
bind(mod .. " + bracketright", ws.cycle(1), "Next workspace in the line (all open, left monitor first, loops)")
hl.gesture({ fingers = 4, direction = "left", action = ws.cycle(-1) })
hl.gesture({ fingers = 4, direction = "right", action = ws.cycle(1) })

-- Modal submaps: double-tap Super = window mode, Super+E = workspace mode
local nudge = 40
local function leave_mode()
  bind("Escape", hl.dsp.submap("reset"), "Leave mode")
  bind("Return", hl.dsp.submap("reset"), "Leave mode")
end

local super_timer
local function super_tap()
  if super_timer then
    super_timer:set_enabled(false)
    super_timer = nil
    hl.dispatch(hl.dsp.submap(hl.get_current_submap() == "window" and "reset" or "window"))
  else
    super_timer = hl.timer(function() super_timer = nil end, { timeout = 300, type = "oneshot" })
  end
end
for _, key in ipairs({ "Super_L", "Super_R" }) do
  bind(mod .. " + " .. key, super_tap, "Window mode toggle (double-tap Super)", { release = true, submap_universal = true })
end

hl.define_submap("window", function()
  for _, d in ipairs(hjkl) do
    local dir = d[2]
    local dx = dir == "left" and -nudge or dir == "right" and nudge or 0
    local dy = dir == "up" and -nudge or dir == "down" and nudge or 0
    bind("SHIFT + " .. d[1], function()
      local w = hl.get_active_window()
      if w and w.floating then
        hl.dispatch(hl.dsp.window.move({ x = dx, y = dy, relative = true }))
      else
        hl.dispatch(hl.dsp.window.move({ direction = dir }))
      end
    end, "Move window " .. dir, { repeating = true })
    bind("CTRL + " .. d[1], hl.dsp.window.resize({ x = dx, y = dy, relative = true }),
      "Resize window " .. dir, { repeating = true })
  end
  bind("H", ws.window_to_neighbor(-1), "Move window to previous workspace in the line")
  bind("L", ws.window_to_neighbor(1), "Move window to next workspace in the line")
  for n = 0, 9 do
    local label = n == 0 and "`" or tostring(n)
    for _, key in ipairs({ n == 0 and "grave" or tostring(n), "code:" .. keypad[n] }) do
      bind(key, ws.window_to_slot(n == 0 and 10 or n), "Move window to slot " .. label .. " in this group")
      bind("CTRL + " .. key, ws.window_to_group(n), "Move window to workspace group " .. label)
    end
  end
  bind("F", hl.dsp.window.fullscreen(), "Fullscreen (toggle)")
  bind("M", hl.dsp.window.fullscreen({ mode = "maximized" }), "Maximize (toggle)")
  bind("V", hl.dsp.window.float({ action = "toggle" }), "Float / tile window")
  bind("G", hl.dsp.group.toggle(), "Group / ungroup window (tabs)")
  bind("SHIFT + G", hl.dsp.window.move({ out_of_group = true }), "Remove window from group")
  bind("bracketleft", hl.dsp.group.prev(), "Previous tab in group")
  bind("bracketright", hl.dsp.group.next(), "Next tab in group")
  for _, d in ipairs(hjkl) do
    bind("ALT + " .. d[1], hl.dsp.window.move({ into_group = d[2] }),
      "Move window into group " .. d[2], { repeating = true })
  end
  local floated_for_pin = {}
  bind("P", function()
    local w = hl.get_active_window()
    if not w then return end
    if w.pinned then
      hl.dispatch(hl.dsp.window.pin())
      if floated_for_pin[w.address] then hl.dispatch(hl.dsp.window.float({ action = "unset" })) end
      floated_for_pin[w.address] = nil
    else
      if not w.floating then
        hl.dispatch(hl.dsp.window.float({ action = "set" }))
        floated_for_pin[w.address] = true
      end
      hl.dispatch(hl.dsp.window.pin())
    end
  end, "Pin window to every workspace (toggle)")
  leave_mode()
end)

bind(mod .. " + E", hl.dsp.submap("workspace"), "Workspace mode")
hl.define_submap("workspace", function()
  for _, d in ipairs(hjkl) do
    bind(d[1], ws.workspace_toward(d[2]), "Move workspace to monitor " .. d[2])
  end
  bind("V", ws.toggle_float_workspace, "Toggle float-only mode for this workspace")
  leave_mode()
end)

-- Mouse drag
bind(mod .. " + mouse:272", hl.dsp.window.drag(), "Move window (drag)", { mouse = true })
bind(mod .. " + mouse:273", hl.dsp.window.resize(), "Resize window (drag)", { mouse = true })

-- Screenshots & screen recording
bind(mod .. " + SHIFT + S", run("shot region"), "Screenshot region")
bind("Print", run("shot monitor"), "Screenshot monitor")
bind(mod .. " + S", run("shot monitor"), "Screenshot monitor")
bind(mod .. " + SHIFT + R", run("screenrec region"), "Record region")
bind(mod .. " + R", run("screenrec monitor"), "Record monitor")
bind(mod .. " + CTRL + R", run("screenrec window"), "Record focused window (red border, stays on it)")

-- Notifications
bind(mod .. " + D", run("dnd"), "Toggle do not disturb")
bind(mod .. " + N", run("notif toggle"), "Notification pane")
bind(mod .. " + SHIFT + N", run("notif clear"), "Dismiss all notifications")

-- Media, volume, brightness (active on lock screen)
bind("XF86AudioPlay", run("media play-pause"), "Play / pause", { locked = true })
bind("XF86AudioPause", run("media play-pause"), "Play / pause", { locked = true })
bind("XF86AudioNext", run("media next"), "Next track", { locked = true })
bind("XF86AudioPrev", run("media previous"), "Previous track", { locked = true })
local held = { locked = true, repeating = true }
bind("XF86AudioRaiseVolume", run("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%+"), "Volume up", held)
bind("XF86AudioLowerVolume", run("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"), "Volume down", held)
bind("XF86AudioMute", run("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"), "Mute", { locked = true })
bind("XF86MonBrightnessUp", run("brightnessctl set 5%+"), "Brightness up", held)
bind("XF86MonBrightnessDown", run("brightnessctl set 5%-"), "Brightness down", held)

-- Hex dictation (programs.hex in home/programs.nix)
bind("CTRL + SHIFT + SPACE", hl.dsp.global("anomaly.hex:dictation"), "Dictate (Hex)")
bind("CTRL + ALT + V", hl.dsp.global("anomaly.hex:paste-last"), "Paste last dictation (Hex)")

-- Mac-style Chrome tab keys (Super as Cmd). Only combos no desktop bind uses:
-- Super+1-9, [ ], C, L, R and N keep their desktop meaning in Chrome too.
-- `ghostty` holds the mods for the same action in Ghostty, if it has one. A grouped
-- Ghostty window switches group members instead on keys with a `group` action.
local function chrome(keys, mods, key, description, opts)
  local ghostty, group = opts and opts.ghostty, opts and opts.group
  bind(keys, function()
    local w = hl.get_active_window()
    if not w then return end
    if w.class == "google-chrome" then
      hl.dispatch(hl.dsp.send_shortcut({ mods = mods, key = key }))
    elseif group and w.group then
      hl.dispatch(group)
    elseif ghostty and w.class == "com.mitchellh.ghostty" then
      hl.dispatch(hl.dsp.send_shortcut({ mods = ghostty, key = key }))
    end
  end, description .. " (Chrome" .. (ghostty and ", Ghostty" or "") .. (group and ", group" or "") .. ")")
end
chrome(mod .. " + T", "CTRL", "T", "New tab", { ghostty = "CTRL SHIFT" })
chrome(mod .. " + W", "CTRL", "W", "Close tab", { ghostty = "CTRL SHIFT" })
chrome(mod .. " + SHIFT + T", "CTRL SHIFT", "T", "Reopen closed tab")
chrome(mod .. " + ALT + H", "CTRL", "Page_Up", "Previous tab", { ghostty = "CTRL", group = hl.dsp.group.prev() })
chrome(mod .. " + ALT + L", "CTRL", "Page_Down", "Next tab", { ghostty = "CTRL", group = hl.dsp.group.next() })
chrome(mod .. " + SHIFT + bracketleft", "CTRL", "Page_Up", "Previous tab", { ghostty = "CTRL" })
chrome(mod .. " + SHIFT + bracketright", "CTRL", "Page_Down", "Next tab", { ghostty = "CTRL" })
