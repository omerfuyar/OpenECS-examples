-- a font that is gone does not keep a tool from starting: the default font takes its place; and another font shows at once, in the title bar and in panels
return {
  preset = "preset_font.lua",
  run = function(test)
    local function width(name)
      return (test.call("draw.measure", test.call("draw.font", name), "Hello, William", 20, 1))
    end

    -- the title bar names the tool in the core's font
    local function titleWidth()
      return test.titleBar()[1].rect.width
    end

    local default, title = width("ui"), titleWidth()
    test.match({ default > 0, width("mono") }, { true, default }, "both of draw's fonts are their default, which is the same file")
    test.match({ test.setting("ecs.font"), test.setting("draw.monoFont") }, { "resources/JetBrainsMono-Regular.ttf", "resources/JetBrainsMono-Regular.ttf" }, "the values in effect")
    test.match(test.session().workspaces[1].windows[1].panels[1].state.fontRefused, "'gone.ttf' is not there", "why the preset's font is not in effect")

    -- a plugin that asks for a font by its path hears that there is none
    local font, why = test.call("draw.font", "gone.ttf")
    test.match({ font, why:find("gone.ttf", 1, true) ~= nil }, { nil, true }, "no font, and why")

    test.setSetting("ecs.font", "resources/Roboto-Regular.ttf")
    test.wait()
    test.match({ width("ui") < default, titleWidth() < title }, { true, true }, "a proportional font is narrower, in panels and in the title bar")
    test.match(width("mono"), default, "and the monospace font is as it was")

    -- a file that is gone, or that is no font, is refused, so the font stays as it is
    local roboto = width("ui")
    test.match((pcall(test.setSetting, "ecs.font", "gone.ttf")), false, "a font that is gone, chosen while the tool runs")
    test.match((pcall(test.setSetting, "draw.monoFont", "resources/settings.lua")), false, "a file that is no font")
    test.wait()
    test.match({ width("ui"), test.setting("ecs.font"), width("mono") }, { roboto, "resources/Roboto-Regular.ttf", default }, "the fonts stay")
    test.match(#test.errors(), 0, "no errors")
  end,
}
