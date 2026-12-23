-- a value that a setting does not take is ignored and said once, also when setting another setting finds every value in effect again, and
-- a saved session leaves it out; a setting whose limits hold no value, or not its default, is not declared
return {
  preset = "preset_ignored.lua",
  run = function(test)
    local function state()
      return test.session().workspaces[1].windows[1].panels[1].state
    end

    test.wait()
    test.match(test.setting("greeter.color"), "green", "purple is no choice, so the default is in effect")
    test.match(test.setting("greeter.size"), 32, "200 is above the max, so the default is in effect")
    test.match(state().ignored, 2, "the core says each")

    test.setSetting("greeter.name", "you")
    test.setSetting("greeter.size", 40)
    test.wait()
    test.match(state().ignored, 2, "and says each once")
    test.match(test.session().settings, { ["greeter.name"] = "OpenECS" }, "the session keeps the preset's name")
    test.match({ test.session().settings["greeter.color"], test.session().settings["greeter.size"] }, {}, "and leaves the colour and the size out")

    -- each declaration of mistaken is a misuse, and none is declared
    test.call("mistaken.declare")
    test.match(test.session().pluginState.mistaken.state.refused, { "above", "default", "text", "whole", "step" }, "the declarations that the core refuses")
    test.match(#test.misuses(), 5, "the misuses, each once")
  end,
}
