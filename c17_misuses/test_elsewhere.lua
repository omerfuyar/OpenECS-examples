-- a function that is for the main thread only says so when a plugin calls it on another one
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
  end,
}
