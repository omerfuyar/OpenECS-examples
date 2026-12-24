---@type ecs.Manifest
return {
  name = "thumbnail_c",
  version = "0.1.0",
  api = 10,
  description = "Small pictures of files that image reads in the background, from C",
  depends = { draw = "0.1", image = "0.1" },
  type = "native",
}
