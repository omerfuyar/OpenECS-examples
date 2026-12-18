---@type ecs.Manifest
return {
  name = "notes",
  version = "0.1.0",
  api = 10,
  description = "A tool of notes, whose folder the files panel shows",
  depends = { files = "0.1", ui = "0.1", fs = "0.1", history = "0.1" },
  type = "lua",
}
