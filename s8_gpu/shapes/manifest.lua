---@type ecs.Manifest
return {
  name = "shapes",
  version = "0.1.0",
  api = 10,
  description = "A panel that draws gpu's shapes in Lua, as draw has them: rounded rectangles, circles, outlines, clipping, styled text and an icon of ui's",
  depends = { draw = "0.1", gpu = "0.1", ui = "0.1" },
  type = "lua",
}
