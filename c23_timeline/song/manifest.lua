---@type ecs.Manifest
return {
  name = "song",
  version = "0.1.0",
  api = 10,
  description = "A song's loudness under a ruler of its time, with marks that are dragged along it, built with ui's timeline",
  depends = { draw = "0.1", gpu = "0.1", ui = "0.1" },
  type = "lua",
}
