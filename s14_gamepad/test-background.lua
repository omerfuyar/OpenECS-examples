-- Every program hears a gamepad, so one that the user did not turn to hears it only with gamepad.background: turned off, what a gamepad holds is let go, and
-- what it does then is not heard; turned on again, what it holds by then is pressed
return {
  preset = "preset.lua",
  run = function(test)
    local function state()
      return test.session().workspaces[1].windows[1].panels[1].state
    end

    test.key("Space")
    test.waitUntil(function() return #state().pads > 0 end, 5, "a gamepad")

    -- a system may give the test's window the focus, as a desktop does, and a tool with the focus hears a gamepad whatever the setting says
    if state().focused then
      test.setSetting("gamepad.background", false)
      test.key("A")
      test.waitUntil(function() return #state().presses > 1 end, 5, "two presses, with the focus")
      return
    end

    test.keyEvent("A", true, 0, false)
    test.waitUntil(function() return #state().presses > 0 end, 5, "a press")

    test.setSetting("gamepad.background", false)
    test.waitUntil(function() return #state().presses > 1 end, 5, "the button let go")
    test.key("B")
    test.wait(0.1)

    test.setSetting("gamepad.background", true)
    test.waitUntil(function() return #state().presses > 2 end, 5, "the button that is still held")
    test.keyEvent("A", false, 0, false)
    test.waitUntil(function() return #state().presses > 3 end, 5, "its release")
    test.match(state(), { presses = { "a down", "a up", "a down", "a up" } }, "the presses, without those that came between")
  end,
}
