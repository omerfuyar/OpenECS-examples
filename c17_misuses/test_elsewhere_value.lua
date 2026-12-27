-- a value is the main thread's too, so one that a plugin reads on another thread says so, as every other function does
return {
  preset = "preset.lua",
  run = function(test)
    test.call("clumsy_c.workElsewhere", true)
    local said = test.waitUntil(function()
      return test.misuses()[1]
    end, 10, "the work ran")
    test.match(said, "ECSValue_GetInteger runs on the main thread only; use ECS_RunOnMainThread", "what the core says")
    test.waitUntil(function() return test.panel(2).fault == said end, 10, "the plugin's panel shows it")
  end,
}
