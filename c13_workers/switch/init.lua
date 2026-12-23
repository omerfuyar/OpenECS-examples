-- Functions that disable and enable the primes plugin while its workers count, so the test checks that the core stops them with it.
-- A plugin may be disabled at any time, by the user or by another plugin: its workers stop, and its panels become placeholders that keep
-- their state until it is enabled again. And a worker whose script fails, whose error the plugin's done gets.

local ecs = require("ecs")

local failure = "" -- the error of the worker that fails

-- bound functions run as a key would run them, so a test runs them with test.call
ecs.service.register({
  disable = { sig = "void()", doc = "Disable the primes plugin", fn = function() ecs.plugins.disable("primes") end },
  enable = { sig = "void()", doc = "Enable the primes plugin", fn = function() ecs.plugins.enable("primes") end },
  fail = { sig = "void()", doc = "Start a worker whose script fails", fn = function()
    assert(ecs.worker.start({ file = "fails.lua", done = function(_, message) failure = message end }))
  end },
  failure = { sig = "string()", doc = "Get the error of the worker that failed, or an empty text", fn = function() return failure end },
})
