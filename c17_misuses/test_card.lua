-- a panel whose callback raises an error fails alone: the card in its place says why, and its buttons, which name their keys, restart and close it
return {
  preset = "preset.lua",
  run = function(test)
    local glass = 3
    local function touch()
      local rect = test.rect(glass)
      test.click(rect.x + rect.width / 2, rect.y + rect.height / 2)
    end
    -- the middle of a button of the card
    local function at(index)
      local rect = test.panel(glass).buttons[index].rect
      return rect.x + rect.width / 2, rect.y + rect.height / 2
    end

    touch()
    local card = test.panel(glass)
    assert(card.fault and card.fault:find("the glass breaks at a touch", 1, true), card.fault)
    test.match(card.buttons, { { label = "Restart", keys = "Alt+W, R", enabled = true }, { label = "Close", keys = "Alt+W, X", enabled = true } }, "the card's buttons")
    test.match({ test.panel(1).fault, test.panel(1).buttons }, {}, "the plugin's other panel goes on")

    -- the button under the pointer is lighter, as the title bar's and a dialog's are
    local rect = card.buttons[1].rect
    test.match(test.pixel(rect.x + 4, rect.y + rect.height / 2), test.setting("ecs.colorButton"), "a button")
    test.move(at(1))
    test.match(test.pixel(rect.x + 4, rect.y + rect.height / 2), test.setting("ecs.colorButtonHover"), "the button under the pointer")

    test.click(at(1))
    test.match({ test.panel(glass).fault, test.panel(glass).buttons }, {}, "Restart brings the glass back")

    -- a right click on the card opens the panel's menu, as one on its tab does
    touch()
    local place = test.rect(glass)
    test.click(place.x + place.width / 2, place.y + place.height - 20, 3)
    local entries = {}
    for _, entry in ipairs(test.menu()) do
      entries[entry.label] = entry.keys
    end
    test.match(entries, { Close = "Alt+W, X", Restart = "Alt+W, R" }, "the panel's menu")
    test.key("Escape")

    -- in a locked group, Close is dimmed, and a click on it does nothing
    test.key("Alt+W")
    test.key("L")
    test.match(test.panel(glass).buttons, { { label = "Restart", enabled = true }, { label = "Close", enabled = false } }, "the buttons in a locked group")
    test.click(at(2))
    test.match(#test.panels(), 3, "the locked panel stays")
    test.key("Alt+W")
    test.key("L")

    -- a card too narrow for both buttons has one below the other, and one too low for the error cuts it off above them
    test.setSetting("ecs.scale", 4)
    local restart, close = test.panel(glass).buttons[1].rect, test.panel(glass).buttons[2].rect
    place = test.rect(glass)
    test.match({ restart.x - close.x, close.y > restart.y + restart.height, close.y + close.height < place.y + place.height }, { 0, true, true }, "the buttons of a small card")

    -- a button wider than its card is cut off there, and is not under the pointer over the panel beside, which its rest would reach
    test.setSetting("ecs.scale", 1)
    local beside = test.rect(2)
    place = test.rect(glass)
    test.drag(place.x + place.width / 2, place.y + 5, beside.x + 10, beside.y + beside.height / 2)
    test.setSetting("ecs.scale", 4)
    beside, restart = test.rect(2), test.panel(glass).buttons[1].rect
    assert(restart.width < rect.width * 4 and restart.x + restart.width < beside.x, "the card cuts its button off")
    test.move(beside.x + 8, restart.y + restart.height / 2)
    test.match(test.pixel(restart.x + 8, restart.y + restart.height / 2), test.setting("ecs.colorButton"), "the button beside the pointer")
    test.move(restart.x + 8, restart.y + restart.height / 2)
    test.match(test.pixel(restart.x + 8, restart.y + restart.height / 2), test.setting("ecs.colorButtonHover"), "the wide button under the pointer")
    test.setSetting("ecs.scale", 1)

    test.click(at(2))
    test.match(#test.panels(), 2, "Close closes the glass")
  end,
}
