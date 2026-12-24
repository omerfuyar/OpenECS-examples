-- A plugin whose start fails after it started a worker and a timer, and listened to an event. The core stops the worker and removes everything
-- that the plugin registered (OpenECS DESIGN 9.7), so none of its functions runs later. No preset names it: the test enables it.

local ecs = require("ecs")

local function tooLate()
  error("A function of a plugin that failed to start runs.")
end

assert(ecs.worker.start({ file = "waits.lua", message = tooLate, done = tooLate }))
assert(ecs.timer.start(0.02, true, tooLate))
ecs.event.subscribe("ecs.pluginsChanged", tooLate)

error("This start fails on purpose.")
