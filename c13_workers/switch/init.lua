-- Functions that disable and enable the primes plugin while its workers count, so the test checks that the core stops them with it.
-- A plugin may be disabled at any time, by the user or by another plugin: its workers stop, and its panels become placeholders that keep
-- their state until it is enabled again. And a worker whose script fails, whose error the plugin's done gets; and one whose first message asks
-- the user a question, while the next ones wait.

local ecs = require("ecs")

local failure = "" -- the error of the worker that fails
local heard = {} -- the messages that came from the worker that counts, and the answer, in their order

-- bound functions run as a key would run them, so a test runs them with test.call
ecs.service.register({
  disable = { sig = "void()", doc = "Disable the primes plugin", fn = function() ecs.plugins.disable("primes") end },
  enable = { sig = "void()", doc = "Enable the primes plugin", fn = function() ecs.plugins.enable("primes") end },
  enableNamed = { sig = "void(string name)", doc = "Enable a plugin, such as one whose start fails", fn = function(name) ecs.plugins.enable(name) end },
  fail = { sig = "void()", doc = "Start a worker whose script fails", fn = function()
    assert(ecs.worker.start({ file = "fails.lua", done = function(_, message) failure = message end }))
  end },
  ask = { sig = "void()", doc = "Start a worker whose first message asks a question", fn = function()
    assert(ecs.worker.start({ file = "sends.lua", message = function(value)
      heard[#heard + 1] = ("message %d"):format(value)
      if value == 1 then
        -- the dialog waits here for the user, on the main thread; no plugin's code runs meanwhile (OpenECS DESIGN 7.7)
        heard[#heard + 1] = ("button %d"):format(ecs.dialog.showMessage("Messages", "The first message came. Take the others?", { "Take them", "Drop them" }))
      end
    end, done = function() heard[#heard + 1] = "done" end }))
  end },
  heard = { sig = "string()", doc = "Get the messages that came from the worker, and the answer", fn = function() return table.concat(heard, ", ") end },
  failure = { sig = "string()", doc = "Get the error of the worker that failed, or an empty text", fn = function() return failure end },
})
