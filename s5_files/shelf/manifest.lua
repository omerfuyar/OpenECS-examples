---@type ecs.Manifest
return {
  name = "shelf",
  version = "0.1.0",
  api = 10,
  description = "A shelf of texts, one of which is its cover: it tells the files panel what it does with them",
  depends = { files = "0.1", fs = "0.1" },
  type = "lua",
}
