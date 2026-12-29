-- a mistake in a function that a plugin gave another one to call later costs the plugin that gave it, and the one that calls it goes on
return {
  preset = "preset.lua",
  run = function(test)
    test.call("clumsy.hearLater")
    test.waitUntil(function() return test.panel(1).fault end, 5, "the plugin that gave the function is disabled")
    local said = "bad argument #1 to 'switch' (a workspace's number, from 1 to 10, expected)"
    test.match(test.misuses(), { said }, "the mistake")
    test.match(test.panel(1).fault:find(said, 1, true), 1, "the plugin's panel shows it")
    test.match({ test.panel(2).fault == nil, test.call("clumsy_c.isWorking") }, { true, false }, "the plugin that called it goes on")
  end,
}
