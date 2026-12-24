-- A worker's script that sends a message every hundredth of a second, until it is stopped.

local ecs = require("ecs")

while true do
  ecs.worker.send("still here")
  ecs.worker.receive(0.01)
end
