---@type ecs.Manifest
return {
  name = "switch",
  version = "0.1.0",
  api = 10,
  description = "Disables and enables the tally plugin, whose functions the counter and this plugin keep",
  depends = { counter = "0.1" },
  type = "lua",
}
