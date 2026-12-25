-- a pop-out window that holds a locked group asks before it closes: Cancel keeps the window and the lock, and Unlock and close closes its panels
return {
  preset = "preset-scaled.lua",
  run = function(test)
    local windows = test.session().workspaces[1].windows
    local canvas, clock, popped = windows[1][1].panels[1].id, windows[1][2].panels[1].id, windows[2].panels[1].id

    local function groups()
      return #test.session().workspaces[1].windows
    end
    -- the place of the button that closes a window, which is the last one of its title bar, once it stays: a compositor on Wayland gives the
    -- windows their sizes a moment after they open
    local function closeButton()
      local rect, passes = { x = -1, y = -1, width = 0, height = 0 }, 0
      test.waitUntil(function()
        local bar = test.titleBar()
        local now = bar[#bar].rect
        passes = now.x == rect.x and now.y == rect.y and passes + 1 or 0
        rect = now
        return passes == 20
      end, 5, "the window's size stays")
      return rect
    end
    -- a click on that button
    local function close(number)
      test.window(number)
      local rect = closeButton()
      test.click(rect.x + rect.width / 2, rect.y + rect.height / 2)
    end
    local function lock(panel)
      local rect = test.rect(panel)
      test.window(rect.window)
      test.click(rect.x + rect.width / 2, rect.y + rect.height / 2)
      test.call("ecs.layout.lock")
    end

    test.window(2)
    closeButton()
    lock(popped)
    close(2)
    test.match(test.dialog(), { title = "Close this window?", message = "It holds a locked group: " .. test.panel(popped).title .. ".", buttons = { "Unlock and close", "Cancel" } }, "the question")
    test.key("Escape")
    test.match({ test.dialog() == nil, groups(), test.session().workspaces[1].windows[2].locked }, { true, 2, true }, "Escape keeps the window and the lock")

    -- after that question, the one about its unsaved work comes as for every window
    close(2)
    test.key("Return")
    test.match({ test.dialog().title, groups() }, { "Unsaved work", 2 }, "the question about unsaved work")
    test.key("Escape")
    test.match({ groups(), test.session().workspaces[1].windows[2].locked }, { 2, true }, "Cancel there keeps the window and the lock too")
    close(2)
    test.key("Return")
    test.key("Right")
    test.key("Return")
    test.match({ test.dialog() == nil, groups() }, { true, 1 }, "Unlock and close, and Discard, close the window")

    -- a window without a locked group closes at once
    test.window(1)
    local rect = test.rect(clock)
    test.click(rect.x + rect.width / 2, rect.y + rect.height / 2)
    test.call("ecs.layout.popOut")
    test.match(groups(), 2, "the clock popped out")
    close(2)
    test.match({ test.dialog() == nil, groups(), test.rect(canvas).window }, { true, 1, 1 }, "no question without a lock")
  end,
}
