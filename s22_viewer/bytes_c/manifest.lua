---@type ecs.Manifest
return {
  name = "bytes_c",
  version = "0.1.0",
  api = 10,
  description = "A view of the viewer's in C: a file's bytes, sixteen to a row, a page at a time",
  depends = { fs = "0.1", ui = "0.1", viewer = "0.1" },
  type = "native",
}
