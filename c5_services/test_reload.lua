-- a plugin that reloads leaves nothing of the functions that it registered, nor of the code behind them; C code that calls them, as bonus does, reloads
-- with it. c4_settings/test_reload.lua checks the same of a plugin's settings and events
return {
  preset = "preset.lua",
  run = function(test)
    local panel = test.rect(1)
    test.click(panel.x + 5, panel.y + 5)

    -- the memory of the tool's Lua code, in kilobytes, after some reloads of tally
    local function reload(count)
      for _ = 1, count do
        test.call("ecs.panel.reloadPlugin")
        test.wait()
      end

      collectgarbage()
      collectgarbage()
      return collectgarbage("count")
    end

    local memory = reload(5)
    local more = reload(20) - memory
    test.match(test.panel(1), { type = "tally.panel", fault = nil }, "the tally after its reloads")
    test.match(test.call("tally.addTo", "reloads", 2), 2, "a function after the reloads")
    assert(more < 200, ("20 reloads keep %d kB more"):format(more))
  end,
}
