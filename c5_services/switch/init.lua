-- Functions that disable and enable the tally plugin, as the user or another plugin may at any time. The counter and this plugin each keep a
-- function that tally gave them: while tally is disabled, a call of that function runs nothing, and tally gives a new one when it starts again.

local ecs = require("ecs")
local counter = require("counter")

local watchers = {} -- the functions that other plugins gave to watch the switch

local function tell(on)
  for _, watcher in ipairs(watchers) do
    watcher(on)
  end
end

-- a watcher whose plugin stopped runs nothing any more, so it goes (OpenECS DESIGN 10.4)
ecs.event.subscribe("ecs.pluginsChanged", function()
  for i = #watchers, 1, -1 do
    if ecs.service.isGone(watchers[i]) then
      table.remove(watchers, i)
    end
  end
end)

ecs.service.register({
  watchers = { sig = "int()", doc = "Gives how many functions watch the switch", fn = function() return #watchers end },
  -- a plugin is disabled only once nothing enabled depends on it, as bonus does on tally
  disable = {
    sig = "void()",
    doc = "Disable the tally plugin, and bonus, which depends on it",
    fn = function()
      ecs.plugins.disable("bonus")
      ecs.plugins.disable("tally")
      tell(false)
    end,
  },
  enable = {
    sig = "void()",
    doc = "Enable the tally plugin, then bonus",
    fn = function()
      ecs.plugins.enable("tally")
      ecs.plugins.enable("bonus")
      tell(true)
    end,
  },
  -- a function of type "keep fn<...>" may be called after the call that gave it, in Lua as in C
  watch = {
    sig = "void(keep fn<void(bool on)> watcher)",
    doc = "Calls a function with each use of the switch, until the program exits",
    fn = function(watcher)
      watchers[#watchers + 1] = watcher
    end,
  },
  -- the counter calls this plugin's function, so what fails in it is told in this plugin's name
  fail = {
    sig = "void()",
    doc = "Watches the counters with a function that fails",
    fn = function()
      counter.watch(function()
        error("no luck")
      end)
    end,
  },
})
