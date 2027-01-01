-- a view that locks the pointer gets all of its events, and turns by how far the mouse moves, wherever it goes; the lock ends when the view asks, and whenever the user needs the
-- pointer elsewhere, which the view hears
return {
  preset = "preset.lua",
  run = function(test)
    local function state(id)
      return test.panel(id).test
    end

    local function near(actual, expected, message)
      assert(math.abs(actual - expected) < 0.01, ("%s: %s, not %s"):format(message, actual, expected))
    end

    -- the view in Lua, and the one in C, beside another view in Lua
    local other = 2

    for id, name in pairs({ [1] = "in Lua", [3] = "in C" }) do
      local view, beside = test.rect(id), test.rect(other)
      local x, y = view.x + 60, view.y + 80
      local overX, overY = beside.x + 30, beside.y + 90

      -- without a lock, the view does not turn, and the pointer goes where it goes
      test.move(overX, overY)
      test.move(x + 10, y)
      test.match(state(id), { locked = false, heading = 0, x = 70, y = 80 }, name .. ", before")

      -- a press locks the pointer: it stays, and each move turns the view, over another view and past the OS window too
      test.click(x, y)
      test.match(state(id), { locked = true, heading = 0, x = 60, y = 80 }, name .. ", a press")
      local before = state(other)
      test.move(x + 50, y + 25)
      near(state(id).heading, 10, name .. ", 50 pixels to the right")
      near(state(id).pitch, -5, name .. ", 25 pixels down")
      test.move(overX, overY)
      test.move(x - 5000, y)
      near(state(id).heading, 80, name .. ", 5000 pixels to the left of the press, which is 1000 degrees")

      -- the wheel is the view's too, wherever the mouse went
      test.wheel(overX, overY, 2)
      test.match(state(id), { locked = true, field = 80, x = 60, y = 80 }, name .. ", the wheel")
      test.match(state(other), before, "the view beside " .. name .. " heard nothing")

      -- the view gives the pointer back, and hears it once
      test.key("Escape")
      test.match(state(id), { locked = false, unlocks = 1 }, name .. ", Escape")
      local heading = state(id).heading
      test.move(x + 20, y)
      test.match(state(id), { heading = heading, x = 80, y = 80 }, name .. ", a move after it")

      -- a key locks it wherever it is over the OS window: it leaves the view under it, and its place stays
      test.move(overX, overY)
      local leaves = state(other).leaves
      test.key("F")
      test.match({ state(id).locked, state(other).leaves - leaves }, { true, 1 }, name .. ", F, with the pointer over the other view")
      test.move(overX + 5, overY)
      test.match(state(id), { x = overX - view.x, y = overY - view.y }, name .. ", its place")
      test.key("Escape")
      test.move(overX, overY)
      test.match(state(other), { x = 30, y = 90 }, "the view beside " .. name .. " gets the pointer again")
    end

    -- a key's place is the one on a US keyboard, whatever the layout types with it: on a French keyboard, the key at W's place types Z
    for id, name in pairs({ [1] = "in Lua", [3] = "in C" }) do
      local rect = test.rect(id)
      test.click(rect.x + 60, rect.y + 80)
      test.key("Escape")
      local before = state(id)
      test.key("W")
      near(state(id).pitch, before.pitch + 10, name .. ", W")
      test.layout({ W = "z", Z = "w", A = "q", Q = "a" })
      test.key("W")
      test.key("A")
      test.match({ state(id).pitch, state(id).heading }, { state(id).pitch, before.heading }, name .. ", the keys that type W and A on a French keyboard")
      test.key("Z")
      near(state(id).pitch, before.pitch + 20, name .. ", Z on a French keyboard")
      test.key("Q")
      near((before.heading - state(id).heading) % 360, 10, name .. ", Q on a French keyboard")
      test.layout()
      test.match(state(id).cursor, "none", name .. " hides the pointer")
    end

    -- the core gives the pointer back when the user needs it elsewhere: the view hears it, and the other view gets the next move
    local view, beside = test.rect(1), test.rect(other)
    local x, y = view.x + 60, view.y + 80

    local function ends(how, act, after)
      test.click(x, y)
      local unlocks = state(1).unlocks
      test.match(state(1).locked, true, "locked before " .. how)
      act()
      test.match(state(1), { locked = false, unlocks = unlocks + 1 }, how .. " ends the lock")
      after()
      beside = test.rect(other)
      test.move(beside.x + 10, beside.y + 90)
      test.move(beside.x + 30, beside.y + 90)
      test.match(state(other), { x = 30, y = 90 }, "the other view gets the pointer after " .. how)
    end

    local function escape()
      test.key("Escape")
    end

    ends("the core prefix", function() test.key("Alt+W") end, escape)
    ends("the tool's menu", function() test.call("ecs.app.menu") end, escape)
    ends("the focus on another panel", function() test.call("ecs.layout.focusRight") end, function() end)
    ends("another workspace", function() test.call("ecs.workspace.switch2") end, function() test.call("ecs.workspace.switch1") end)

    -- a press while it is locked leaves a mark, wherever the mouse went, and Delete asks before it removes the marks: the question's buttons need the pointer
    test.click(x, y)
    test.click(x + 5000, y)
    test.match(state(1), { locked = true, marks = 1, x = 60, y = 80 }, "a press while the pointer is locked")
    escape()
    local answered = false
    ends("a message dialog", function()
      test.key("Delete")
      test.match(test.dialog().message, "Remove the marks of this view?", "the question")
      local remove = test.dialog().rects[1]
      test.click(remove.x + remove.width / 2, remove.y + remove.height / 2)
      answered = test.dialog() == nil
    end, function() end)
    test.match({ answered, state(1).marks }, { true, 0 }, "a click on Remove")

    -- a press with Shift carries where the view looks to the other one
    local direction = state(1).heading
    test.match(math.abs(direction - state(other).heading) > 1, true, "the views look elsewhere")
    ends("a drag", function() test.press(x, y, 1, "Shift") end, function()
      test.move(beside.x + 40, beside.y + 40)
      test.release(beside.x + 40, beside.y + 40)
    end)
    test.match(state(other).heading, direction, "the other view looks there")

    -- the panel's menu, which a right click on its grip opens, locks it once the menu is closed
    test.move(view.x + view.width / 2, view.y + 4)
    test.click(view.x + view.width / 2, view.y + 4, 3)
    test.choose("Look around")
    test.match({ test.menu(), state(1).locked }, { nil, true }, "Look around in the panel's menu")
    escape()

    -- while a divider is dragged, the pointer cannot be locked, and the panel hears why
    local middle, below = view.x + view.width / 2, (view.y + view.height + beside.y) / 2
    test.press(middle, below)
    test.key("F")
    test.match({ state(1).locked, state(1).why ~= nil }, { false, true }, "F while a divider is dragged")
    test.release(middle, below)
    test.key("F")
    test.match({ state(1).locked, state(1).why }, { true, nil }, "F after it")

    -- a panel whose plugin reloads, one in a window of its own and one that closes give it back too
    test.setSetting("ecs.reloadPlugins", true)
    test.call("ecs.panel.reloadPlugin")
    test.wait()
    test.match(state(1), { locked = false, unlocks = 0 }, "a view whose plugin reloaded")
    test.move(beside.x + 20, beside.y + 90)
    test.match(state(other).x, 20, "the other view gets the pointer after the reload")

    ends("a window of its own", function() test.call("ecs.layout.popOut") end, function() end)
    test.key("F")
    test.match(state(1).locked, true, "locked in its own window")
    test.call("ecs.layout.close")
    test.match(#test.panels(), 2, "the view is closed")
    test.move(beside.x + 25, beside.y + 90)
    test.match(state(other).x, 25, "the other view gets the pointer after the close")
  end,
}
