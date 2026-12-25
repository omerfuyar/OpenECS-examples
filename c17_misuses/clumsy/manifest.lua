---@type ecs.Manifest
return {
  name = "clumsy",
  version = "0.1.0",
  api = 10,
  description = "Mistakes in what a plugin gives the core, in Lua",
  depends = { clumsy_c = "0.1" },
  type = "lua",
}
