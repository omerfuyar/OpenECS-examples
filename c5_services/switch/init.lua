-- Functions that disable and enable the tally plugin, as the user or another plugin may at any time. The counter keeps a function that tally
-- gave it: while tally is disabled, a call of that function runs nothing, and tally gives a new one when it starts again.

local ecs = require("ecs")

ecs.service.register({
  -- a plugin is disabled only once nothing enabled depends on it, as bonus does on tally
  disable = {
    sig = "void()",
    doc = "Disable the tally plugin, and bonus, which depends on it",
    fn = function()
      ecs.plugins.disable("bonus")
      ecs.plugins.disable("tally")
    end,
  },
  enable = {
    sig = "void()",
    doc = "Enable the tally plugin, then bonus",
    fn = function()
      ecs.plugins.enable("tally")
      ecs.plugins.enable("bonus")
    end,
  },
})
