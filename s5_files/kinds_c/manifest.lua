---@type ecs.Manifest
return {
  name = "kinds_c",
  version = "0.1.0",
  api = 6,
  description = "A kind of file registered with fs from C, and other plugins' kinds extended",
  depends = { fs = "0.1" },
  type = "native",
}
