-- a new console's Show dropdown starts from the setting console.show, Warning by default; a console restored from a session
-- keeps its own level
return {
  preset = "preset_show.lua",
  run = function(test)
    test.match(test.setting("console.show"), "Warning", "console.show is Warning by default")
    local levels = {}
    for _, panel in ipairs(test.panels()) do
      if panel.type == "console.log" then
        levels[#levels + 1] = test.panel(panel.id).state.show
      end
    end
    test.match(levels, { "warn", "error" }, "a new console shows Warning, and a restored one its own level")

    -- Show offers only the levels that have entries, and the one shown: no error was logged, so only the console that shows Error offers it
    local offered = {}
    for _, panel in ipairs(test.panels()) do
      if panel.type == "console.log" then
        local has = false
        for _, level in ipairs(test.panel(panel.id).state.offered or {}) do
          has = has or level == "error"
        end
        offered[#offered + 1] = has
      end
    end
    test.match(offered, { false, true }, "Error is offered only where it is shown")
  end,
}
