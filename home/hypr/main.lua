-- Hyprland look, input, monitors/lid docking, and session autostart.
-- Keybinds & submaps live in ./binds.lua; workspace grid/float helpers in ./workspaces.lua.
local home = os.getenv("HOME")

------------------------------------------------------------------------------
-- Monitors & lid docking
------------------------------------------------------------------------------
-- Every monitor at its preferred mode; hyprmon saves per-output overrides to
-- ~/.local/state/hyprmon/hyprmon.lua (outside the repo, so pcall).
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1 })
pcall(dofile, home .. "/.local/state/hyprmon/hyprmon.lua")

local function lid_closed()
  local f = io.open("/proc/acpi/button/lid/LID/state")
  if not f then return false end
  local closed = f:read("*a"):find("closed") ~= nil
  f:close()
  return closed
end

local function docked()
  for _, m in ipairs(hl.get_monitors()) do
    if m.name ~= "eDP-1" then return true end
  end
  return false
end

-- DisplayLink (evdi) stall: disabling eDP-1 also modesets DVI-I-1 mid
-- page-flip, aquamarine drops the late flip event as stale, the next commit
-- gets EBUSY, and the dock screen stops repainting. A screencopy renders a
-- fresh frame without a modeset and unsticks it; force_renderer_reload
-- modesets again and hits the same race. So: a throwaway screenshot.
-- ponytail: fixed delays; raise them if the dock screen still sticks.
local function unstick_dock(ms)
  hl.timer(function() hl.exec_cmd("grim - >/dev/null") end,
    { timeout = ms, type = "oneshot" })
end

local function panel_off_if_docked()
  if not docked() then return end
  hl.monitor({ output = "eDP-1", disabled = true })
  unstick_dock(1000)
end

-- Decide at config load so a reload with lid shut never flashes eDP-1 on.
if lid_closed() then panel_off_if_docked() end
hl.bind("switch:on:Lid Switch", panel_off_if_docked,
  { locked = true, description = "Lid closed: laptop screen off when docked" })
hl.bind("switch:off:Lid Switch", hl.dsp.exec_cmd("hyprctl reload"),
  { locked = true, description = "Lid opened: restore laptop screen" })
hl.on("monitor.added", function(m)
  if m and m.name == "eDP-1" then return end
  if lid_closed() then panel_off_if_docked() end
end)

------------------------------------------------------------------------------
-- Look and input
------------------------------------------------------------------------------
hl.env("NIXOS_OZONE_WL", "1")
hl.env("XCURSOR_THEME", "capitaine-cursors-white") -- matches lib/theme.nix cursor
hl.env("XCURSOR_SIZE", "24")

hl.config({
  input = {
    kb_layout = "us",
    follow_mouse = 1,
    natural_scroll = false,
    touchpad = { natural_scroll = false },
  },
  general = {
    gaps_in = 4,
    gaps_out = 8,
    border_size = 2,
    resize_on_border = true,
    col = {
      active_border = "rgb(5c5c5c)",   -- lib/theme.nix colors.muted
      inactive_border = "rgb(000000)", -- focused-only: same as the background
    },
  },
  decoration = { rounding = 0 },
  group = {
    col = {
      border_active = "rgb(5c5c5c)",        -- colors.muted (idle active)
      border_inactive = "rgb(000000)",      -- focused-only, same as background
      border_locked_active = "rgb(f5a524)", -- colors.warn
      border_locked_inactive = "rgb(5c5c5c)",
    },
    groupbar = {
      font_family = "Atkinson Hyperlegible Next",
      font_size = 12,
      font_weight_active = 600,
      font_weight_inactive = 500,
      height = 26,
      gaps_in = 3,
      gaps_out = 4,
      indicator_height = 2,
      rounding = 0,
      text_padding = 8,
      text_offset = 1,
      render_titles = true,
      scrolling = true,
      col = {
        active = "rgb(333333)",         -- colors.borderSubtle
        inactive = "rgb(121212)",       -- colors.bgDim
        locked_active = "rgb(f5a524)",  -- colors.warn
        locked_inactive = "rgb(5c5c5c)", -- colors.muted
      },
      text_color = "rgb(ffffff)",               -- colors.fgBright
      text_color_inactive = "rgb(a0a0a0)",      -- colors.fgMuted
      text_color_locked_active = "rgb(000000)",
      text_color_locked_inactive = "rgb(e6e6e6)", -- colors.fg
    },
  },
  cursor = { enable_hyprcursor = false },
  misc = {
    background_color = 0xff000000,
    disable_hyprland_logo = true,
    disable_splash_rendering = true,
  },
})

-- Border state. The width never changes (no re-tiling); only colors do.
-- A lone tiled window hides its border (black), modes turn it amber, and
-- `screenrec window` tags the recorded window "rec" (red until it stops).
-- Later rules win, so the recording border shows on a lone window too.
local lone_border = hl.window_rule({
  name = "lone-window-border",
  match = { float = false, workspace = "w[tv1]" },
  border_color = "rgb(000000)",
})
hl.window_rule({ name = "recording-border", match = { tag = "rec" }, border_color = "rgb(ff8080)" }) -- colors.crit
local border = {
  idle = "rgb(5c5c5c)", -- colors.muted
  mode = "rgb(f5a524)", -- colors.warn
  sweep = { colors = { "rgb(5c5c5c)", "rgb(ffffff)", "rgb(5c5c5c)" }, angle = 45 },
}
local in_mode, settle = false, nil
local function set_active_border(c)
  hl.config({
    general = { col = { active_border = c } },
    group = { col = { border_active = c } },
  })
end

hl.on("keybinds.submap", function(name)
  in_mode = name ~= ""
  lone_border:set_enabled(not in_mode)
  set_active_border(in_mode and border.mode or border.idle)
end)

-- Focus sweep: a bright band runs once around the newly focused window's
-- border (borderangle, style "once"), then the border settles back to solid
-- grey. Modes own the border: no sweep.
hl.on("window.active", function()
  if in_mode then return end
  set_active_border(border.sweep)
  if settle then settle:set_enabled(false) end
  settle = hl.timer(function()
    settle = nil
    if not in_mode then set_active_border(border.idle) end
  end, { timeout = 1600, type = "oneshot" }) -- just after the 1.5 s sweep ends
end)
hl.curve("sweep", { type = "bezier", points = { { 0.65, 0.05 }, { 0.36, 1 } } }) -- ease in-out
hl.animation({ leaf = "borderangle", enabled = true, speed = 15, bezier = "sweep", style = "once" })

for _, leaf in ipairs({ "workspaces", "workspacesIn", "workspacesOut" }) do
  hl.animation({ leaf = leaf, enabled = false, speed = 1, bezier = "default" })
end
hl.layer_rule({ name = "vicinae-no-anim", match = { namespace = "vicinae" }, no_anim = true })
hl.layer_rule({ name = "notif-pane-no-anim", match = { namespace = "notif-pane" }, no_anim = true })

------------------------------------------------------------------------------
-- Autostart
------------------------------------------------------------------------------
hl.workspace_rule({ workspace = "1", monitor = "HDMI-A-1", default = true })
hl.workspace_rule({ workspace = "2", monitor = "eDP-1", default = true })

-- Every Chrome window (herdr-office's --app window too) belongs to one Chrome
-- process, so exec_cmd's workspace rule (matched by PID) can't place them.
-- Open them one at a time and move each new matching window to its workspace.
-- Armed only in hyprland.start, so a config reload can't grab later windows.
local chrome = "google-chrome-stable --profile-directory=Default"
local chrome_queue = {}
local startup_chrome = {
  { ws = 2, class = "^google%-chrome$", cmd = chrome },
  { ws = 11, class = "^google%-chrome$",
    cmd = chrome .. " --new-window https://app.slack.com/client https://discord.com/app" },
  { ws = 1, class = "^chrome%-127%.0%.0%.1__", cmd = os.getenv("HOME") .. "/p/herdr-office/bin/herdr-office" },
}

hl.on("window.open", function(w)
  local job = chrome_queue[1]
  if not (job and w and w.class:match(job.class)) then return end
  table.remove(chrome_queue, 1)
  hl.dispatch(hl.dsp.window.move({ workspace = job.ws, window = "address:" .. w.address, follow = false }))
  if chrome_queue[1] then hl.exec_cmd(chrome_queue[1].cmd) end
end)

hl.on("hyprland.start", function()
  -- Boot autologin (modules/desktop/session.nix) locks straight away, so the
  -- only password prompt is hyprlock, on every screen including the dock.
  -- The dock screen can miss hyprlock's first frame (same evdi stall as the
  -- lid), so unstick it once hyprlock is up.
  if os.getenv("HYPR_AUTOLOGIN") then
    hl.exec_cmd("hyprlock")
    unstick_dock(2000)
  end
  chrome_queue = startup_chrome
  hl.exec_cmd(chrome_queue[1].cmd)
  hl.exec_cmd("herdr-app", { workspace = 3 })
  hl.exec_cmd("obsidian", { workspace = 21 })
end)
