---@type ecs.Manifest
return {
  name = "words_c",
  version = "0.1.0",
  api = 10,
  description = "Counts the words of text files, in a panel and without windows, written in C",
  depends = { ui = "0.1" },
  type = "native",
}
