-- a window opens at its size in layout units times ecs.scale, so it shows as much at each scale, but no larger than the display, which is 3840 by
-- 2160 pixels in a test; a pop-out window of the preset does the same, and the session keeps its size in layout units
return {
  preset = "preset-scaled.lua",
  run = function(test)
    local windows = test.session().workspaces[1].windows
    local canvas, clock, popped = windows[1][1].panels[1].id, windows[1][2].panels[1].id, windows[2].panels[1].id

    local function near(a, b)
      return math.abs(a - b) <= 1
    end
    -- the size of a window, whose title bar ends with the button that closes it, and whose lowest panel ends at the margin
    local function size(number, panel)
      test.window(number)
      local right = 0
      for _, item in ipairs(test.titleBar()) do
        right = math.max(right, item.rect.x + item.rect.width)
      end
      local rect = test.rect(panel)
      test.window(1)
      return right, rect.y + rect.height + test.setting("ecs.dividerSize") * 2
    end

    -- on Wayland, the compositor of the checks gives the windows its own sizes
    if os.getenv("SDL_VIDEO_DRIVER") == "wayland" then
      return
    end

    local width, height = size(1, canvas)
    test.match({ near(width, 2000), near(height, 2160) }, { true, true }, "the main window: " .. width .. " by " .. height)
    width, height = size(2, popped)
    test.match({ near(width, 800), near(height, 600 + test.setting("ecs.titleBarHeight") * 2) }, { true, true }, "the popped out window: " .. width .. " by " .. height)
    test.match({ windows[2].width, windows[2].height }, { 400, 300 }, "the size that the session keeps")

    -- a panel that is popped out keeps its size, and gets at least 200 layout units each way
    local before = test.rect(clock)
    test.click(before.x + before.width / 2, before.y + before.height / 2)
    test.call("ecs.layout.popOut")
    windows = test.session().workspaces[1].windows
    test.match({ near(before.width, 200), windows[3].width, near(windows[3].height, before.height / 2) }, { true, 200, true }, "the clock popped out")
  end,
}
