-- a panel that a session restores has its number while it is made, so the history that it takes then is still its own at Ctrl+Z; and after the layout
-- is reset, the late news of the panels that closed takes nothing from the new ones (OpenECS DESIGN 6.2, 6.5)
return {
  session = "saved/kept.lua",
  run = function(test)
    local function check(when)
      local number
      for _, panel in ipairs(test.panels()) do
        number = panel.type == "tally.panel" and panel.id or number
      end

      local place, add = test.rect(number), test.panel(number).test.rects.add
      test.click(place.x + add.x + add.width / 2, place.y + add.y + add.height / 2)
      test.match(test.panel(number).test.count, 1, "the count " .. when)
      test.key("Ctrl+Z")
      test.match(test.panel(number).test.count, 0, "the count after Ctrl+Z, " .. when)
      return number
    end

    test.match(check("as the session was restored"), 7, "the number that the session names")
    test.call("ecs.layout.reset")
    test.wait()
    check("after the layout was reset")
  end,
}
