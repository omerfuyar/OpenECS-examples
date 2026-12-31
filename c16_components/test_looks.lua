-- a component's dropdown, colour and curve in a panel and in a popup of ui's: what the user chooses in what each opens runs its callback as one
-- of that panel's, or that popup's, so ui.panel gives it there and ui.redraw draws it; and a colour picked from the screen goes to a picker that
-- a popup opened too
return {
  preset = "preset_looks.lua",
  run = function(test)
    local panel = test.rect(1)

    local function state()
      return test.panel(1).test
    end

    -- the middle of an element of the component, in the window: in the panel, or in the popup that shows it
    local function at(where, id, across)
      local rects = where == "panel" and state().rects or state().inPopup
      local host, rect = where == "panel" and panel or test.popup(1), rects[id]
      return host.x + rect.x + rect.width * (across or 0.5), host.y + rect.y + rect.height / 2
    end

    local function check(where, picker)
      -- a dropdown's choice, and one in a folder: a panel's folders are the core's menu, and a popup shows a folder at a time
      test.click(at(where, "size"))
      test.key("Down")
      test.key("Return")
      test.match({ state()[where].size, state()[where].own.size }, { 2, true }, where .. ": a dropdown's choice")
      test.click(at(where, "kind"))

      if where == "panel" then
        test.choose("Metal")
        test.choose("Iron")
      else
        test.key("Up")
        test.key("Return")
        test.key("Down")
        test.key("Return")
      end

      test.match({ state()[where].kind, state()[where].own.kind }, { 2, true }, where .. ": a choice in a folder")

      -- the colour picker: a press in its square, a colour typed there, and one from the screen
      test.click(at(where, "tint"))
      local open = test.popup(picker)
      test.click(open.x + open.width * 0.5, open.y + open.height * 0.2)
      test.match({ state()[where].tint ~= "#336699FF", state()[where].own.tint }, { true, true }, where .. ": a colour in the picker")
      local x, y = panel.x + 5, panel.y + panel.height - 5
      test.click(open.x + open.width - 16, open.y + open.height - 16)
      test.click(x, y)
      test.match({ state()[where].tint:sub(1, 7), state()[where].own.tint }, { test.pixel(x, y), true }, where .. ": a colour from the screen")
      test.key("Escape")
    end

    check("panel", 1)

    -- a curve's point has a menu in a panel; a popup opens none
    test.click(at("panel", "fade"))
    local x, y = at("panel", "fade")
    test.click(x, y, 3)
    test.choose("Delete")
    test.match({ state().panel.points, state().panel.own.fade }, { 2, true }, "a point deleted from the curve's menu")

    test.click(panel.x + state().open.x + 10, panel.y + state().open.y + 10)
    test.wait()
    check("popup", 2)
    test.match(test.errors(), {}, "the errors")
  end,
}
