-- checks of the menus that the plugin fills, which the tests of the picker in Lua and in C share (OpenECS DESIGN 6.11): the title bar shows
-- the menus that the preset names, in its order; Colour holds the plugin's items in their groups, a submenu made when it opens, with the
-- current colour marked, and a reset whose label and state its functions give; the panel's menu shows the type's own item after the core's.
-- plugin is the picker's plugin, picker or picker_c
return function(test, plugin)
  local menus = {}
  local colour ---@type table

  for _, part in ipairs(test.titleBar()) do
    if part.kind == "menu" then
      menus[#menus + 1] = part.label
      colour = part.label == "Colour" and part or colour
    end
  end

  test.match(menus, { "File", "Colour", "Panel", "Window" }, "the preset's menus, in its order")

  local function openColour()
    test.click(colour.rect.x + colour.rect.width / 2, colour.rect.y + colour.rect.height / 2)
  end

  local function titleColour()
    return test.pixel(colour.rect.x + 3, colour.rect.y + colour.rect.height / 2)
  end

  -- the group choose, then a line, then the group reset; the reset is dimmed while the colour is the first one
  test.move(test.rect(1).x + 50, test.rect(1).y + 100)
  local plain = titleColour()
  test.move(colour.rect.x + colour.rect.width / 2, colour.rect.y + colour.rect.height / 2)
  local lit = titleColour()
  test.call(plugin .. ".reset")
  openColour()
  test.match(test.menu(), { { label = "Choose", enabled = true }, { label = "Find…", enabled = true }, { label = "Pick from the screen", enabled = true }, { label = "Reset", enabled = false } }, "the menu Colour")

  -- the title under the pointer is lit, and not any more once its menu closed with the pointer over an entry
  test.match(lit ~= plain, true, "the title under the pointer is lit")
  test.move(colour.rect.x + 20, colour.rect.y + colour.rect.height + 45)
  test.key("Escape")
  test.match({ test.menu() == nil, titleColour() }, { true, plain }, "the menu closes, and its title is not lit")

  -- the submenu is made when it opens, with the current colour marked, and an entry runs its function as the plugin
  openColour()
  test.choose("Choose")
  test.match(#test.menu(), 6, "every colour in the submenu")
  test.choose("Blue")
  test.match(test.menu(), nil, "the menu closes")
  openColour()
  test.choose("Choose")
  test.match(test.menu()[3], { label = "Blue", keys = "\u{2022}" }, "the chosen colour is marked")
  test.key("Escape")
  test.key("Escape")

  -- the reset's label and state follow the colour
  openColour()
  test.match(test.menu()[4], { label = "Reset to grey", enabled = true }, "the reset can be used")
  test.choose("Reset to grey")
  openColour()
  test.match(test.menu()[4], { label = "Reset", enabled = false }, "the reset is dimmed again")
  test.key("Escape")

  -- the panel's menu, a right click on its tab row, shows the core's entries, then the type's own under the plugin's name
  -- a panel alone in its group has no tab row, but a grip at the middle of its top edge, which shows while the pointer is near it
  local panel = test.rect(1)
  test.move(panel.x + panel.width / 2, panel.y + 4)
  test.click(panel.x + panel.width / 2, panel.y + 4, 3)
  local entries = test.menu()
  test.match(entries[1], { label = "Close" }, "the core's entries first")
  test.match({ entries[#entries - 1], entries[#entries] }, { { label = plugin, enabled = false }, { label = "Reset the colour", enabled = true } }, "the type's own item, by its function's description")
  test.key("Escape")
end
