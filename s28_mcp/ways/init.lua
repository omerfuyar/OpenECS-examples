-- Offered functions that take and give every type, and that end in other ways, for test.lua.

local ecs = require("ecs")

ecs.struct.register("point", "float x, float y, int marks[2]")
ecs.struct.register("pair", "float[2]") -- a list, as a matrix is

local TYPES = "bool on, int count, int64 big, float ratio, double exact, color tint, string text, value<string[]> words, value any, "
  .. "struct<ways.point> point, struct<ways.pair> pair"

ecs.service.register({
  back = {
    sig = ("void(%s, keep fn<void(%s, string error)> done)"):format(TYPES, TYPES),
    doc = "Gives back what it gets\n@param text Any text",
    outside = true,
    fn = function(...)
      local count = select("#", ...)
      local values = { ... }
      values[count](unpack(values, 1, count - 1))
    end,
  },

  bytes = {
    sig = "buffer(buffer bytes, string<path> path, out string full)",
    doc = "Gives back bytes, and a full path\n@param path A file\n@param full Its full path\n@return The bytes",
    outside = true,
    fn = function(bytes, path) return bytes, path end,
  },

  number = { sig = "double(double number)", doc = "Gives a number divided by zero for 0", outside = true, fn = function(number) return 1 / number end },
  nothing = { sig = "value(value any)", doc = "Gives nothing for nothing", outside = true, fn = function(any) return any end },
  raise = { sig = "void()", doc = "Breaks", outside = true, fn = function() error("it broke") end },
  wait = { sig = "void(keep fn<void(string error)> done)", doc = "Never ends", outside = true, fn = function() end },
  quit = { sig = "void(keep fn<void(string error)> done)", doc = "Quits the tool", outside = true, fn = function() ecs.app.quit() end },

  -- the names of two tools that only a number tells apart
  ["a.b_c"] = { sig = "int()", doc = "One", outside = true, fn = function() return 1 end },
  ["a_b.c"] = { sig = "int()", doc = "Two", outside = true, fn = function() return 2 end },
})
