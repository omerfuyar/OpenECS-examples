-- a panel's controls near its top edge are its own: the core's grip does not cover them, and shows beside them, under the pointer
-- (ECSPanel_SetControls from C, panel:setControls from Lua). Each canvas's brush chip is such a control, at its top left
return {
  preset = "preset.lua",
  run = function(test)
    test.call("ecs.workspace.switch3")
    local canvases = test.session().workspaces[3].windows[1][1]

    for i, language in ipairs({ "C", "Lua" }) do
      local id = canvases[i].panels[1].id
      local rect = test.rect(id)

      -- a press on the chip, inside the grip's zone, works the chip: it opens the canvas's menu, and draws no stroke
      test.move(rect.x + 18, rect.y + 12)
      test.click(rect.x + 18, rect.y + 12)
      local menu = test.menu()
      test.match(menu and menu[1].label, "Clear the canvas", "a press on the " .. language .. " canvas's chip opens its menu")
      test.key("Escape")
      test.match(#test.session().workspaces[3].windows[1][1][i].panels[1].state.strokes, 0, "no stroke on the " .. language .. " canvas")

      -- beside the chip, the grip shows under the pointer, away from the middle of the edge, and its right click opens the panel's menu
      test.move(rect.x + 60, rect.y + 4)
      test.click(rect.x + 60, rect.y + 4, 3)
      menu = test.menu()
      test.match(menu ~= nil and menu[1].label ~= "Clear the canvas", true, "the grip beside the " .. language .. " canvas's chip")
      test.key("Escape")
      test.wait(0.6)
    end
  end,
}
