-- four workers count the primes below 100000 at once, the clock keeps going while they count, and Stop ends them

return {
  preset = "preset.lua",
  run = function(test)
    local panel = test.rect(1)

    local function state()
      return test.panel(1).test
    end

    local function at(id, across)
      local rect = state().rects[id]
      return panel.x + rect.x + rect.width * (across or 0.5), panel.y + rect.y + rect.height / 2
    end

    -- waits until the workers are done; each message from a worker wakes the main thread, so the test goes on once the last one came
    local function finish()
      test.waitUntil(function() return not state().running end, 10, "the workers")
    end

    -- the first of the three limits
    test.click(at("limit", 1 / 6))
    test.match(state().limit, "100 000", "the smallest limit")

    test.click(at("start"))
    test.match(state().running, true, "the workers count")
    finish()
    test.match(state(), { running = false, primes = 9592, chunks = 40, refused = true }, "the primes below 100000, and a function that is no message")

    -- the workers count each chunk once, all of them together
    local total = 0

    for _, chunks in pairs(state().done) do
      total += chunks
    end

    test.match(total, 40, "the chunks of all the workers")

    -- test.waitUntil gives what its function gave, and fails the test once its seconds are over; pcall takes that failure here, so the test goes on
    test.match(test.waitUntil(function() return state().primes end, 1), 9592, "test.waitUntil gives what its function gives")
    local waited, why = pcall(test.waitUntil, function() return false end, 0.1, "nothing")
    test.match({ waited, why:find("nothing: waited 0.1 seconds in vain", 1, true) ~= nil }, { false, true }, "test.waitUntil fails after its seconds: " .. tostring(why))

    -- a second start counts again, from nothing
    test.click(at("start"))
    finish()
    test.match(state(), { primes = 9592, chunks = 40 }, "the second count")

    -- the workers never block the main thread, so the panel's clock keeps going while they count the largest limit
    test.click(at("limit", 5 / 6))
    test.click(at("start"))
    test.waitUntil(function() return state().seconds > 0 end, 5, "the clock, going while the workers count")
    test.match(state().running, true, "the workers still count at the clock's first tick")

    -- Stop ends the workers at once: no count comes after it
    test.click(at("stop"))
    local chunks = state().chunks
    test.wait(0.3)
    test.match(state(), { running = false, chunks = chunks }, "the stopped count")
  end,
}
