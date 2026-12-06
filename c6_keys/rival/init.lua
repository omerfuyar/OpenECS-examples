-- A counter with no panel, whose keys for the whole tool are the stepper's too: two plugins that bind one key for the whole tool are an
-- error, and neither runs until the preset or the user's settings bind the key, as preset.lua does for Ctrl+Q.

local ecs = require("ecs")

local count = 0

ecs.service.register({
  count = { sig = "void()", doc = "Count once", fn = function() count += 1 end },
  counted = { sig = "int()", doc = "How many times it counted", fn = function() return count end },
})

-- nil binds a key for the whole tool, below the preset and the user's settings; only to the plugin's own functions
ecs.key.bind(nil, "Ctrl+R", "rival.count")
ecs.key.bind(nil, "Ctrl+Q", "rival.count")
