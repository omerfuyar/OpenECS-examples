---@type ecs.Manifest
return {
  name = "remote",
  version = "0.1.0",
  api = 10,
  description = "Calls what a tool offers outside it, as a server would",
  depends = { ui = "0.1" },
  type = "lua",
}
