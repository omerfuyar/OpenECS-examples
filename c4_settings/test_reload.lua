-- a plugin that reloads leaves nothing of its old code: Lua frees it once nothing keeps it, so many reloads take no more memory than one. LuaJIT frees
-- no type of its FFI, and has room for 65536 of them, so a reload makes no new ones either
local ffi = require("ffi")

return {
  preset = "preset.lua",
  run = function(test)
    local panel = test.rect(1)
    test.click(panel.x + 5, panel.y + 5)

    -- the memory of the tool's Lua code, in kilobytes, and how many types the FFI has, after some reloads of the greeter
    local function reload(count)
      for _ = 1, count do
        test.call("ecs.panel.reloadPlugin")
        test.wait()
      end

      collectgarbage()
      collectgarbage()
      -- types are numbered as they are made
      return collectgarbage("count"), tonumber(ffi.typeof("struct { int last; }"))
    end

    local memory, types = reload(5)
    local laterMemory, laterTypes = reload(20)
    local more = laterMemory - memory
    test.match(test.panel(1), { type = "greeter.panel", fault = nil }, "the greeter after its reloads")
    assert(more < 200, ("20 reloads keep %d kB more"):format(more))
    assert(laterTypes - types < 20, ("20 reloads make %d types more"):format(laterTypes - types))
  end,
}
