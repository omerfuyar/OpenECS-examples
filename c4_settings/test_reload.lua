-- a plugin that reloads leaves nothing of its old code: Lua frees it once nothing keeps it, so many reloads take no more memory than one
return {
  preset = "preset.lua",
  run = function(test)
    local panel = test.rect(1)
    test.click(panel.x + 5, panel.y + 5)

    -- the memory of the tool's Lua code, in kilobytes, after some reloads of the greeter
    local function reload(count)
      for _ = 1, count do
        test.call("ecs.panel.reloadPlugin")
        test.wait()
      end

      collectgarbage()
      collectgarbage()
      return collectgarbage("count")
    end

    local before = reload(5)
    local more = reload(20) - before
    test.match(test.panel(1), { type = "greeter.panel", fault = nil }, "the greeter after its reloads")
    assert(more < 500, ("20 reloads keep %d kB more"):format(more))
  end,
}
