-- a tool may bind Escape, as this preset does: while a value of ui's is dragged, Escape ends the drag and runs nothing else, and other keys do nothing;
-- after the release, the key runs what the tool gave it
return {
  preset = "preset_keys.lua",
  run = function(test)
    for number, type in ipairs({ "button.panel", "button_c.panel" }) do
      local width = test.rect(number).width

      local function state()
        return test.panel(number).test
      end

      local function at(id, across, down)
        local box, rect = test.rect(number), state().rects[id]
        return box.x + rect.x + rect.width * across, box.y + rect.y + rect.height * (down or 0.5)
      end

      -- the drag of each control, its places from and to, and what Escape leaves
      for _, drag in ipairs({ { "volume", 0.5, 0.5, 0.9 }, { "count", 0.5, 0.5, 0.9 }, { "ramp", 0.03, 0.85, 0.4 }, { "fade", 0.5, 0.5, 0.7 } }) do
        local id, from, down, to = drag[1], drag[2], drag[3], drag[4]
        local before = state()
        test.press(at(id, from, down))
        test.move(at(id, to, down))
        test.key("F5")
        test.key("Alt+W")
        test.key("Escape")
        test.release(at(id, to, down))
        local after = state()
        test.match({ after.volume, after.count, #after.fade, after.ramp[1].position }, { before.volume, before.count, #before.fade, before.ramp[1].position },
          ("Escape during the drag of %s in %s"):format(id, type))
        test.match({ test.rect(number).width, test.menu() == nil }, { width, true }, ("Escape runs nothing during the drag of %s in %s"):format(id, type))
      end

      test.key("Escape")
      test.match(test.rect(number).width > width, true, "Escape maximizes " .. type .. " after the release")
      test.key("Escape")
      test.match(test.rect(number).width, width, "and restores it")
    end

    test.match(test.errors(), {}, "the errors")
  end,
}
