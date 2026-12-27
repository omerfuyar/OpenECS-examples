---@type ecs.Manifest
return {
  name = "wave_c",
  version = "0.1.0",
  api = 10,
  description = "A panel in C that draws a text on a wave, from the glyphs that draw gives",
  type = "native",
  depends = { draw = "0.1" },
}
