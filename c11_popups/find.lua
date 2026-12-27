-- checks of the finder that the tests of the picker in Lua and in C share: the title bar shows the field Find a colour at its right, before
-- the window buttons, with its keys; a click on it opens the finder below it, which takes typed text, as a panel's field does, and shows
-- the colours whose names hold it; Return takes the chosen one; Ctrl+F opens it too; and Delete asks before it takes one out, which hides the
-- finder until the answer. fn is the function of the field, picker.find or picker_c.find
return function(test, fn)
  local field, minimize

  for _, part in ipairs(test.titleBar()) do
    field = part.label == "Find a colour" and part or field
    minimize = part.label == "minimize" and part or minimize
  end

  test.match(field, { kind = "button", side = "right", look = "field", keys = "Ctrl+F" }, "the field at the right of the title bar")
  test.match(field.rect.x + field.rect.width <= minimize.rect.x, true, "the field before the window buttons")
  test.match(math.abs(field.rect.width - 200) < 0.5, true, "the field is as wide as its entry's width")

  test.click(field.rect.x + field.rect.width / 2, field.rect.y + field.rect.height / 2)
  local finder = test.popup(1)
  test.match({ finder.x, finder.y }, { field.rect.x, field.rect.y + field.rect.height }, "the finder opens below the field")
  test.match(#test.menu(), 6, "the finder shows every colour")

  -- typed text reaches the finder, not the panel; Backspace takes a character off, a whole one, also one of two bytes
  test.text("pü")
  test.match(#test.menu(), 0, "nothing holds the text")
  test.key("Backspace")
  test.match(test.menu(), { { label = "Purple" } }, "the colour that holds the text")
  test.match(#test.menu(), 1)
  test.key("Backspace")
  test.text("gre")
  test.match(test.menu(), { { label = "Green", chosen = true } })
  test.key("Return")
  assert(not pcall(test.popup, 1), "Return closed the finder")
  local panel = test.rect(1)
  test.match(test.pixel(panel.x + 10, panel.y + panel.height - 10), "#A3BE8C", "the panel shows the colour found")

  -- Ctrl+F opens it from the panel too, and text typed after the key's release reaches it; Escape closes it
  test.key("Ctrl+F")
  test.match((pcall(test.popup, 1)), true, "Ctrl+F opens the finder")
  test.text("bl")
  test.match(test.menu(), { { label = "Blue" } }, "text typed after Ctrl+F reaches the finder")
  test.match(#test.menu(), 1)

  -- Delete asks with a message dialog, which the finder does not cover: it is off the screen until the answer, then takes typing again. Escape
  -- keeps the colour, and Return takes it out
  local place = test.popup(1)
  local x, y = place.x + place.width - 10, place.y + 5
  local color = test.pixel(x, y)
  test.key("Delete")
  test.match(test.dialog(), { title = "Forget a colour", message = "Take Blue out of the finder?" }, "Delete asks")
  test.match({ (pcall(test.popup, 1)), test.pixel(x, y) ~= color }, { false, true }, "the finder is off the screen while the dialog waits")
  test.key("Escape")
  test.match(test.dialog(), nil, "Escape answers")
  test.match({ test.popup(1), test.pixel(x, y) }, { place, color }, "the finder shows again, where it was")
  test.match(test.menu(), { { label = "Blue" } }, "and keeps the colour")
  test.key("Delete")
  test.key("Return")
  test.match({ test.dialog() == nil, #test.menu() }, { true, 0 }, "Return takes the colour out")
  test.key("Backspace")
  test.key("Backspace")
  test.match(#test.menu(), 5, "the others stay")
  test.text("re")
  test.match(#test.menu(), 2, "the finder takes typing after a question")
  test.key("Escape")
  assert(not pcall(test.popup, 1), "Escape closed the finder")

  -- without a width, a field is as wide as its label and keys; any number of buttons go at the right, in their order, while they fit
  test.call(fn:match("^[^.]+") .. ".addButtons", 10)
  local labels, narrow = {}, nil
  for _, part in ipairs(test.titleBar()) do
    if part.side == "right" then
      labels[#labels + 1] = part.label
      narrow = part.label == "Find" and part or narrow
    end
  end
  test.match(labels, { "Find a colour", "Find", "1", "2", "3", "4", "5", "6", "7", "8", "9", "10" }, "every button at the right, in order")
  local width = narrow and narrow.rect.width or 0
  test.match(width < 200 and width > 40, true, "a field without a width fits its label and keys")
end
