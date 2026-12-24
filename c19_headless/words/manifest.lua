---@type ecs.Manifest
return {
  name = "words",
  version = "0.1.0",
  api = 10,
  description = "Counts the words of text files, in a panel and without windows",
  depends = { ui = "0.1" },
  type = "lua",
}
