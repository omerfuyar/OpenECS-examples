-- checks of the submenu that the tests of the picker in Lua and in C share: the row More opens it beside the menu, with the menu still
-- open; Escape and Left close it alone; a choice in it closes both; and near the window's right edge it opens left of the menu
local ROW = 28

return function(test)
  local panel = test.rect(1)
  test.click(panel.x + 200, panel.y + 100, 3)
  local menu = test.popup(1)

  -- pointing at More, the fifth row, opens the submenu right of the menu, at the row's top
  test.move(menu.x + 20, menu.y + ROW * 4 + 10)
  test.wait()
  local more = test.popup(2)
  test.match(more, { x = menu.x + menu.width, y = menu.y + ROW * 4 }, "the submenu opens beside the menu")
  test.match(test.menu(), { { label = "Orange" }, { label = "Purple" } }, "the submenu takes the keys")

  -- Escape closes the newest menu only, and the menu takes the keys again
  test.key("Escape")
  test.match(test.popup(1), { x = menu.x, y = menu.y }, "the menu stays open")
  assert(not pcall(test.popup, 2), "Escape closed the submenu")
  test.match(#test.menu(), 5, "the menu takes the keys again")

  -- Right opens it from the row chosen, and Left closes it
  test.key("Right")
  test.match(test.menu()[1].label, "Orange")
  test.key("Left")
  assert(not pcall(test.popup, 2), "Left closed the submenu")
  test.match(#test.menu(), 5)

  -- pointing at another row and back at More opens it again; a click in it chooses its colour and closes both menus, the submenu with
  -- its menu
  test.move(menu.x + 20, menu.y + 10)
  test.move(menu.x + 20, menu.y + ROW * 4 + 10)
  test.wait()
  more = test.popup(2)
  test.click(more.x + 20, more.y + ROW + 10) -- Purple
  assert(not pcall(test.popup, 1), "both menus have closed")
  test.match(test.pixel(panel.x + 10, panel.y + panel.height - 10), "#B48EAD", "the panel shows the colour chosen in the submenu")

  -- near the window's right edge, the submenu opens left of the menu
  test.click(panel.x + panel.width - 10, panel.y + 100, 3)
  menu = test.popup(1)
  test.move(menu.x + 20, menu.y + ROW * 4 + 10)
  test.wait()
  more = test.popup(2)
  test.match(more.x + more.width, menu.x, "the submenu opens left of the menu")
  test.key("Escape")
  test.key("Escape")
  assert(not pcall(test.popup, 1), "Escape closed both menus, one at a time")
end
