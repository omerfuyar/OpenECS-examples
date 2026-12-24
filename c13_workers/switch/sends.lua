-- A worker's script that sends three messages one right after another, and ends.

local ecs = require("ecs")

for i = 1, 3 do
  ecs.worker.send(i)
end
