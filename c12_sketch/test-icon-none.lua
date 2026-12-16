-- a preset without an icon leaves the system's default icon on its windows

return {
  preset = "preset-grid.lua",
  run = function(test)
    test.match(test.icon(), nil, "no icon")
  end,
}
