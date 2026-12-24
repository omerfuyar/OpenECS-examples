-- a mistake on another thread while the program quits: the main loop has ended, so nothing disables the plugin any more, and the core frees what it
-- wanted to say of it; a Debug build fails here when something is left
return {
  preset = "preset.lua",
  run = function(test)
    test.call("clumsy_c.workUntilQuit")
    test.waitUntil(function() return test.call("clumsy_c.isWorking") end, 10, "the work started")
  end,
}
