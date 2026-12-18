---@type ecs.Manifest
return {
  name = "button",
  version = "0.1.0",
  api = 10,
  description = "A button that counts clicks, and the other controls of the ui plugin",
  depends = { draw = "0.1", ui = "0.1" }, -- draw and ui load first, so their functions exist when init.lua runs
  type = "lua",
}
