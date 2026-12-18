---@type ecs.Manifest
return {
  name = "editor_c",
  version = "0.1.0",
  api = 10,
  description = "A tool's side of the Git panel, in C: the files it has not saved, which it saves before a commit, and the file it opened",
  depends = { git = "0.1", fs = "0.1" },
  type = "native",
}
