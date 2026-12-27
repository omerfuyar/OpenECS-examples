-- Run it with: OpenECS --fresh --preset examples/s25_keys/preset.lua
---@type ecs.Preset
return {
  format = 5,
  name = "keys",
  version = "0.1.0",
  app = { id = "openecs.example.keys", name = "Keys" },
  hint = "{counter.count} counts; the key list changes, removes and adds keys in your settings, and {keys.open} opens it in any tool",
  depends = { counter = "0.1", keys = "0.1" },
  pluginsDir = ".",
  -- the preset binds keys for the whole tool; the user's settings, which the key list writes, win over them. A keyboard that does not type ; by
  -- itself, as a German one, has the key at its place instead, and the key list shows it as that keyboard labels it
  keys = { ["Ctrl+J"] = "counter.count", ["Ctrl+;"] = "counter.count", F10 = "counter.count", F2 = "counter.count",
    ["counter.panel"] = { ["Ctrl+B"] = "counter.count" } },
  -- the title bar's menus: the counter adds its function to Counter, which shows its description and its keys
  menus = { "File", "Counter", "Panel" },
  workspaces = {
    {
      name = "Main",
      windows = {
        {
          split = "horizontal",
          { share = 1, panels = { { type = "counter.panel" } } },
          { share = 2, panels = { { type = "keys.list" } } },
        },
      },
    },
  },
}
