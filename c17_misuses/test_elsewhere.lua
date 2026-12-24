-- a function that is for the main thread only says so when a plugin calls it on another one, and the main thread then disables the plugin
return {
  preset = "preset.lua",
  run = function(test)
    test.call("clumsy_c.workElsewhere")
    local said
    test.waitUntil(function()
      said = test.misuses()
      return #said > 0
    end, 10, "the work ran")
    test.match(said, { "ECSWorkspace_GetCount runs on the main thread only; use ECS_RunOnMainThread" }, "what the core says")
    test.waitUntil(function() return test.panel(2).fault == said[1] end, 10, "the plugin's panel shows it")
  end,
}
