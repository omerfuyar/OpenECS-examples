-- Space plugs in a virtual gamepad, which the panel opens when gamepad.added comes; A presses and releases its button a, and E pulls its right trigger
return {
  preset = "preset.lua",
  run = function(test)
    local function state()
      return test.session().workspaces[1].windows[1].panels[1].state
    end

    -- what a gamepad does comes through the system's queue of events, some passes later
    test.key("Space")
    test.waitUntil(function() return #state().pads > 0 end, 5, "a gamepad")
    test.match(state(), { pads = { "Keyboard" } }, "the virtual gamepad")

    test.key("A")
    test.waitUntil(function() return #state().presses > 1 end, 5, "two presses")
    test.match(state(), { presses = { "a down", "a up" } }, "the presses of its button")

    test.keyEvent("E", true, 0, false)
    test.waitUntil(function() return #state().triggers > 0 end, 5, "a trigger that moves")
    test.match(state(), { triggers = { { 0, 1 } } }, "the right trigger pulled")
    test.keyEvent("E", false, 10, false)
  end,
}
