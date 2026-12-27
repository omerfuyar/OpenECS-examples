-- disabling the primes plugin while its workers count stops them: its panel waits as a placeholder, and enabling the plugin again
-- gives the panel back, which counts again from the start; a worker that fails gives its error, which names the file in the plugin's folder; and a
-- worker's message that asks the user a question holds the next ones back until the answer

return {
  preset = "preset-switch.lua",
  run = function(test)
    local panel = test.rect(1)

    local function state()
      return test.panel(1).test
    end

    local function at(id, across)
      local rect = state().rects[id]
      return panel.x + rect.x + rect.width * (across or 0.5), panel.y + rect.y + rect.height / 2
    end

    -- the largest limit, so the workers still count when the plugin goes
    test.click(at("limit", 5 / 6))
    test.click(at("start"))
    test.waitUntil(function() return state().running end, 5, "the workers that count")

    test.call("switch.disable")
    test.wait(0.3)
    test.match(test.panel(1).type, "primes.panel", "the panel's type, kept")
    assert(test.panel(1).fault, "the panel waits as a placeholder")

    test.call("switch.enable")
    test.wait(0.1)
    assert(test.panel(1).fault == nil, test.panel(1).fault)
    test.click(at("limit", 1 / 6))
    test.click(at("start"))

    test.waitUntil(function() return not state().running end, 10, "the workers")

    test.match(state(), { running = false, primes = 9592, chunks = 40 }, "the primes below 100000, after the plugin came back")

    test.call("switch.fail")
    local failure = test.waitUntil(function()
      local text = test.call("switch.failure")
      return text ~= "" and text
    end, 10, "the error of a worker")
    test.match(failure:match("^[^\n]*"), "switch/parts/steps.lua:5: The worker fails.", "the error of a worker's module")

    test.call("switch.ask")
    test.waitUntil(function() return test.dialog() end, 10, "the question that the first message asks")
    test.wait(0.2)
    test.match(test.call("switch.heard"), "message 1", "the messages, while the question waits")
    test.key("Return")
    test.waitUntil(function() return test.call("switch.heard"):find("done") end, 10, "the end of the worker that asked")
    test.match(test.call("switch.heard"), "message 1, button 1, message 2, message 3, done", "the other messages, after the answer")

    -- a plugin whose start fails after it started a worker, in Lua, or work in the background, in C: its error is told, and nothing of it runs later
    for _, name in ipairs({ "unlucky", "unlucky_c" }) do
      test.call("switch.enableNamed", name)
      test.wait()
      local errors = test.errors()
      test.wait(0.3)
      test.match(#(test.errors()), #errors, "the errors after the failed start of " .. name)
    end
  end,
}
