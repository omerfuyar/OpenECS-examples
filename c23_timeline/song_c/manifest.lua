---@type ecs.Manifest
return {
  name = "song_c",
  version = "0.1.0",
  api = 10,
  description = "The song of the song plugin, written in C with ui's macros",
  depends = { draw = "0.1", gpu = "0.1", ui = "0.1" },
  type = "native",
}
