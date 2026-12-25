-- a mistake costs the callback that makes it: a panel that makes one as it opens shows it, and the code that opened the panel, in Lua or in C, goes on
return {
  preset = "preset.lua",
  run = function(test)
    for i, name in ipairs({ "clumsy.openBroken", "clumsy_c.openBroken" }) do
      test.match(test.call(name), true, name .. " goes on")
      test.match(test.misuses(), { "A workspace's number is from 1 to 10, not 12." }, "the panel's mistake")
      test.wait()

      local broken = 0

      for _, panel in ipairs(test.panels()) do
        local fault = test.panel(panel.id).fault
        broken += fault and fault:find("A workspace's number is from 1 to 10, not 12.", 1, true) == 1 and 1 or 0
      end

      test.match(broken, i, "the panels that show it")
      test.match({ test.panel(1).fault == nil, test.panel(2).fault == nil }, { true, true }, "the plugins' other panels go on")
    end
  end,
}
