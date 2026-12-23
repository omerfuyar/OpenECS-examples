-- A plugin whose settings the core refuses to declare, so the test checks that each mistake is found at the declaration, not when a user meets
-- it. A declaration that is not valid is a misuse: it raises an error, which pcall catches here, and the log says why.

local ecs = require("ecs")

local MISTAKES = {
  { name = "above", type = "number", min = 5, max = 1, default = 3 }, -- no number is within these limits
  { name = "default", type = "integer", min = 1 },                    -- a number without a default is 0, which is below the min
  { name = "text", type = "string", max = 5 },                        -- only an integer or a number has limits
  { name = "whole", type = "integer", step = 0.5 },                   -- an integer's steps are whole
  { name = "step", type = "number", step = -1 },                      -- a step is above 0
}

local refused = {} -- the names of the settings that the core did not declare

-- a plugin whose own file misuses a function does not load, so the test calls this once it runs
local function declare()
  for _, desc in ipairs(MISTAKES) do
    if not pcall(ecs.setting.declare, desc) then
      refused[#refused + 1] = desc.name
    end
  end
end

-- a misuse disables the plugin, so the test reads the names in the plugin's state, which the session keeps
ecs.plugin.register({
  saveState = function()
    return { refused = refused }
  end,
  restoreState = function() end,
})

ecs.service.register({
  declare = { sig = "void()", doc = "Declare settings whose limits are mistakes", fn = declare },
})
