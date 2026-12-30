-- a right click opens the menu at the pointer, and a click on a row chooses its colour and closes the menu; near the window's edge
-- the menu keeps inside it; then submenu.lua checks the submenu of the row More, which popup:openPopup opens, and find.lua the finder,
-- which opens below the title bar's field and takes typed text, menus.lua the menus that the plugin fills, and pick.lua a colour that the
-- user picks from the screen
local submenu = dofile(debug.getinfo(1, "S").source:match("^@(.*[/\\])") .. "submenu.lua")
local find = dofile(debug.getinfo(1, "S").source:match("^@(.*[/\\])") .. "find.lua")
local menus = dofile(debug.getinfo(1, "S").source:match("^@(.*[/\\])") .. "menus.lua")
local pick = dofile(debug.getinfo(1, "S").source:match("^@(.*[/\\])") .. "pick.lua")

return {
  preset = "preset.lua",
  run = function(test)
    local panel = test.rect(1)
    test.click(panel.x + 200, panel.y + 100, 3)

    local menu = test.popup(1)
    test.click(menu.x + 20, menu.y + 28 * 2 + 10) -- the third row
    test.match(test.session().workspaces[1].windows[1].panels[1].state, { color = "#5E81AC" })
    assert(not pcall(test.popup, 1), "the menu has closed")

    -- a menu opened at the window's right edge is kept inside the window, as a popup window too, so no compositor moves or shrinks it
    test.click(panel.x + panel.width - 10, panel.y + 100, 3)
    menu = test.popup(1)
    -- the panel fills the window but for a margin as wide on each side
    test.match(menu.x + menu.width <= panel.width + 2 * panel.x, true, "the menu keeps inside the window")
    test.key("Escape")

    -- the core prefix comes before a plugin's open menu popup, closing it
    test.click(panel.x + 200, panel.y + 100, 3)
    test.match(pcall(test.popup, 1), true, "the plugin menu popup opened")
    test.key("Alt+W")
    test.match(pcall(test.popup, 1), false, "Alt+W closes the plugin menu popup")
    test.key("Escape")

    submenu(test)
    menus(test, "picker")
    find(test, "picker.find")
    pick(test, "picker")
  end,
}
