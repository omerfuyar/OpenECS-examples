---@type ecs.Manifest
return {
  name = "tally",
  version = "0.1.0",
  api = 10,
  description = "Panels that count clicks with the counter plugin",
  depends = { counter = "0.1", switch = "0.1", draw = "0.1" },
  type = "lua",
}
