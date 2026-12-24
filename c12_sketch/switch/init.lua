-- Functions that disable and enable the C canvas's plugin, as the user or another plugin may at any time, also while the plugin works in the
-- background (OpenECS DESIGN 14.4).

local ecs = require("ecs")

ecs.service.register({
  disable = { sig = "void()", doc = "Disable the C canvas's plugin", fn = function() ecs.plugins.disable("sketch_c") end },
  enable = { sig = "void()", doc = "Enable the C canvas's plugin", fn = function() ecs.plugins.enable("sketch_c") end },
})
