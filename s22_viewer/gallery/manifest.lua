---@type ecs.Manifest
return {
  name = "gallery",
  version = "0.1.0",
  api = 10,
  description = "Shows its own files in the viewer, one after another, with a view of its own for palettes",
  depends = { fs = "0.1", ui = "0.1", viewer = "0.1" },
  type = "lua",
}
