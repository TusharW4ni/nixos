-- Settings hub, power menu and keybind cheat sheet.
-- The hub itself is the `hub` script (home/hub/), shown in a floating Ghostty
-- window with class dev.tushar.hub.

local mod = "SUPER"
local class = "dev.tushar.hub"

hl.window_rule({
  name = "hub",
  match = { class = "^(dev\\.tushar\\.hub)$" },
  float = true,
  center = true,
  size = "900 600",
})

-- Open the hub (optionally at a section). If a hub window is already open,
-- focus it instead; this also absorbs a power key that fires twice.
local function hub(section)
  return function()
    local open = hl.get_windows({ class = class })
    if open and #open > 0 then
      hl.dispatch(hl.dsp.focus({ window = "class:^(dev\\.tushar\\.hub)$" }))
    else
      hl.exec_cmd("ghostty --class=" .. class .. " -e hub " .. (section or ""))
    end
  end
end

hl.bind(mod .. " + A", hub(), { description = "Settings hub" })
hl.bind(mod .. " + slash", hub("keys"), { description = "Keybind cheat sheet" })
hl.bind(mod .. " + Escape", hub("power"), { description = "Power menu" })
hl.bind("XF86PowerOff", hub("power"), { description = "Power menu" })

