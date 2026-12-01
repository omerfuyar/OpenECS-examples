-- a value of the wrong type is ignored and said once, also when setting another setting finds every value in effect again, and a
-- saved session leaves it out
return {
  preset = "preset_ignored.lua",
  run = function(test)
    local function state()
      return test.session().workspaces[1].windows[1].panels[1].state
    end

    test.wait()
    test.match(test.setting("greeter.color"), "green", "purple is no choice, so the default is in effect")
    test.match(state().ignored, 1, "the core says it")

    test.setSetting("greeter.name", "you")
    test.setSetting("greeter.size", 40)
    test.wait()
    test.match(state().ignored, 1, "and says it once")
    test.match(test.session().settings, { ["greeter.name"] = "OpenECS" }, "the session keeps the preset's name")
    test.match(test.session().settings["greeter.color"], nil, "and leaves the colour out")
  end,
}
