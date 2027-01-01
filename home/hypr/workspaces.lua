-- Workspace grid (10 groups x 10 slots), open-workspace line cycling,
-- directional monitor lookup, and persistent float-only workspace mode.
local M = {}
local home = os.getenv("HOME")

-- 10 groups of 10: id = group * 10 + slot (` is group 0 and slot 10).
local function group_of(id) return math.floor((id - 1) / 10) end
local group_last = {}
hl.on("workspace.active", function(ws)
  if ws and ws.id >= 1 then group_last[group_of(ws.id)] = ws.id end
end)

function M.current_group()
  local ws = hl.get_active_workspace()
  return (ws and ws.id >= 1) and group_of(ws.id) or 0
end

function M.group_target(n) return group_last[n] or n * 10 + 1 end

function M.window_to_slot(slot)
  return function() hl.dispatch(hl.dsp.window.move({ workspace = M.current_group() * 10 + slot })) end
end

function M.window_to_group(n)
  return function()
    if n ~= M.current_group() then hl.dispatch(hl.dsp.window.move({ workspace = M.group_target(n) })) end
  end
end

-- Every open workspace sorted left-to-right by monitor, then by id.
-- With wrap, stepping past either end lands on the other one.
function M.open_neighbor(step, wrap)
  local cur = hl.get_active_workspace()
  if not cur or cur.id < 1 then return end
  local line = {}
  for _, ws in ipairs(hl.get_workspaces()) do
    if ws.id >= 1 then
      line[#line + 1] = { id = ws.id, x = ws.monitor and ws.monitor.x or 0 }
    end
  end
  table.sort(line, function(a, b) return a.x ~= b.x and a.x < b.x or a.x == b.x and a.id < b.id end)
  for i, ws in ipairs(line) do
    if ws.id == cur.id then
      local to = line[wrap and (i + step - 1) % #line + 1 or i + step]
      return to and to.id
    end
  end
end

function M.cycle(step)
  return function()
    local id = M.open_neighbor(step, true)
    if id then hl.dispatch(hl.dsp.focus({ workspace = id })) end
  end
end

function M.window_to_neighbor(step)
  return function()
    local id = M.open_neighbor(step)
    if id then hl.dispatch(hl.dsp.window.move({ workspace = id })) end
  end
end

-- Nearest monitor in a cardinal direction from the focused one, by center point.
function M.monitor_toward(dir)
  local cur
  for _, m in ipairs(hl.get_monitors()) do
    if m.focused then cur = m end
  end
  if not cur then return end
  local best, best_dist
  for _, m in ipairs(hl.get_monitors()) do
    local dx = (m.x + m.width / 2) - (cur.x + cur.width / 2)
    local dy = (m.y + m.height / 2) - (cur.y + cur.height / 2)
    local dist, off = -dx, dy
    if dir == "right" then dist = dx
    elseif dir == "up" then dist, off = -dy, dx
    elseif dir == "down" then dist, off = dy, dx end
    if dist > math.abs(off) and (not best or dist < best_dist) then best, best_dist = m, dist end
  end
  return best
end

function M.workspace_toward(dir)
  return function()
    local ws, m = hl.get_active_workspace(), M.monitor_toward(dir)
    if ws and m then hl.dispatch(hl.dsp.workspace.move({ workspace = ws.id, monitor = m.name })) end
  end
end

-- Float-only workspaces, persisted to ~/.local/state/hypr/float-workspaces.
local float_file = home .. "/.local/state/hypr/float-workspaces"
local float_ws = {}
local f = io.open(float_file)
if f then
  for line in f:lines() do float_ws[tonumber(line) or 0] = true end
  f:close()
end

local function set_float(w, on)
  hl.dispatch(hl.dsp.window.float({ action = on and "enable" or "disable", window = "address:" .. w.address }))
end

local function float_all()
  for id in pairs(float_ws) do
    for _, w in ipairs(hl.get_workspace_windows(id)) do
      if not w.floating then set_float(w, true) end
    end
  end
end
hl.on("window.open", float_all)
hl.on("window.move_to_workspace", float_all)

function M.toggle_float_workspace()
  local ws = hl.get_active_workspace()
  if not ws then return end
  local on = not float_ws[ws.id]
  float_ws[ws.id] = on or nil
  for _, w in ipairs(hl.get_workspace_windows(ws.id)) do
    if w.floating ~= on then set_float(w, on) end
  end
  os.execute("mkdir -p '" .. home .. "/.local/state/hypr'")
  local out = io.open(float_file, "w")
  if out then
    for id in pairs(float_ws) do out:write(id, "\n") end
    out:close()
  end
end

return M
