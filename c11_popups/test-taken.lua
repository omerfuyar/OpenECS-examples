-- the system may take a popup's window away, as some Wayland compositors do when another window gets the focus: the popup closes then, and
-- the tool goes on. Where popups are drawn inside the window, nothing takes them away
return {
  preset = "preset-two.lua",
  run = function(test)
    local panel = test.rect(1)
    test.click(panel.x + 100, panel.y + 100, 3)
    test.match(pcall(test.popup, 1), true, "the menu opened")

    -- the other panel goes out into a window of its own, which gets the focus
    test.call("ecs.layout.focusRight")
    test.call("ecs.layout.popOut")
    test.match(test.rect(2).window, 2, "the other panel in its own window")
    test.wait(0.3)

    -- a menu still opens, and works
    test.key("Escape")
    test.window(1)
    test.click(panel.x + 100, panel.y + 100, 3)
    local menu = test.popup(1)
    test.click(menu.x + 20, menu.y + 28 * 2 + 10)
    test.match(test.session().workspaces[1].windows[1].panels[1].state, { color = "#5E81AC" }, "the menu's row")
  end,
}
