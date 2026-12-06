-- Every build runs the tests of the examples: OpenECS --test examples/c1_hello/test.lua
return {
  preset = "preset.lua", -- relative to this file
  run = function(test)
    -- the preset's panel has the first id; a panel whose plugin failed has a fault
    test.match(test.panel(1), { type = "hello.greeting", title = "Greeting" })
    assert(test.panel(1).fault == nil, test.panel(1).fault)
    -- LuaJIT keeps the traces of a tool's many plugins, past its own limit of 1000, which would throw them all away (DESIGN 9.6)
    -- each of 1200 loops, kept alive, is a trace of its own
    local loops = {}
    for i = 1, 1200 do
      loops[i] = assert(load("local s = 0 for k = 1, 300 do s = s + k * " .. i .. " end return s"))
      loops[i]()
    end
    -- jit.util's definitions name a trace's type, which is a number
    local traceinfo = require("jit.util").traceinfo ---@type fun(n: integer): table?
    assert(traceinfo(1100) ~= nil, "LuaJIT keeps more than 1000 traces")
  end,
}
