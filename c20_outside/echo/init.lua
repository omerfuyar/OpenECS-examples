-- Offered functions that give back what they get, of every type that comes from outside, and that end in each way, for test_types.lua.

local ecs = require("ecs")

ecs.struct.register("point", "float x, float y, int marks[2]")

local TYPES = "bool on, int count, int64 big, float ratio, double exact, color tint, string text, buffer bytes, value any, struct<echo.point> point"

-- the done of a call that has not ended, which answer calls
local waiting

local WAYS = {
  now = function(done) done("now") end,
  twice = function(done)
    done("first")
    done("second")
  end,
  fail = function(done) done(nil, "it failed") end,
  refuse = function() return ecs.fail("it does not start") end,
  misuse = function() ecs.check(false, "it is misused") end,
  raise = function() error("it broke") end,
  wrong = function(done) done({}) end,
  later = function(done) waiting = done end,
}

ecs.service.register({
  back = {
    sig = ("void(%s, keep fn<void(%s, string error)> done)"):format(TYPES, TYPES),
    doc = "Gives back what it gets, of every type",
    outside = true,
    fn = function(...)
      local count = select("#", ...)
      local values = { ... }
      values[count](unpack(values, 1, count - 1))
    end,
  },
  measure = {
    sig = "string(string text, value<string?> suffix, out int length, out struct<echo.point> half)",
    doc = "Gives a result and two outputs\n@param text Any text\n@param suffix What follows it\n@return The text with its suffix",
    outside = true,
    fn = function(text, suffix)
      local whole = text .. (suffix or "")
      return whole, #whole, { x = #whole / 2, y = 0.5, marks = { 1, 2 }, other = true }
    end,
  },
  finish = {
    sig = "void(string way, keep fn<void(string way, string error)> done, out string error)",
    doc = "Ends its call in a way",
    outside = true,
    fn = function(way, done) return WAYS[way](done) end,
  },
  wrong = { sig = "int()", doc = "Gives another type than its signature says", outside = true, fn = function() return "many" end },

  -- what the test runs, and nothing outside does
  answer = { sig = "void()", doc = "Ends the call that waits", fn = function() waiting("late") end },
  disable = { sig = "void(string plugin)", doc = "Disables a plugin", fn = ecs.plugins.disable },
  enable = { sig = "void(string plugin)", doc = "Enables a plugin", fn = ecs.plugins.enable },
})
