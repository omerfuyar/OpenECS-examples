---@type ecs.Manifest
return {
  name = "shelf_c",
  version = "0.1.0",
  api = 10,
  description = "The shelf plugin in C: it tells the files panel what it does with its texts",
  depends = { files = "0.1", fs = "0.1" },
  type = "native",
}
