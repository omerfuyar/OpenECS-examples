-- a console that is not shown counts the entries that it would show in a badge after its title, coloured by the worst of them: the theme's
-- info colour for info, its warning colour for a warning and its error colour for an error; the badge clears when the console shows
return {
  preset = "preset_badge.lua",
  run = function(test)
    local consoles, runners = {}, {}
    for _, panel in ipairs(test.panels()) do
      local list = panel.type == "console.log" and consoles or runners
      list[#list + 1] = panel.id
    end
    local function badges()
      return { test.panel(consoles[1]).badge or "none", test.panel(consoles[2]).badge or "none" }
    end
    local function colors()
      return { test.panel(consoles[1]).badgeColor or "none", test.panel(consoles[2]).badgeColor or "none" }
    end

    -- the runners' tabs show, so both consoles are hidden; the lines that the core logged before are of no matter here
    test.call("ecs.layout.focusUp")
    test.call("ecs.layout.nextTab")
    test.call("ecs.layout.focusDown")
    test.call("ecs.layout.nextTab")
    test.match(badges(), { "none", "none" }, "no badge while nothing came since the consoles were hidden")

    -- an info entry counts in the first console only, which shows from Info; debug in neither
    test.call("console.add", "started", "info", nil, "game")
    test.call("console.add", "a detail", "debug", nil, "game")
    test.match({ badges(), colors() }, { { "1", "none" }, { test.setting("ecs.colorInfo") .. "FF", "none" } }, "an info entry, in the info colour")

    -- a warning and an error: the worst gives the colour, and the second console counts the error alone
    test.call("console.add", "careful", "warn", nil, "game")
    test.match({ badges(), colors() }, { { "2", "none" }, { test.setting("ecs.colorWarning") .. "FF", "none" } }, "a warning, in the warning colour")
    test.call("console.add", "broken", "error", nil, "game")
    test.match({ badges(), colors() }, { { "3", "1" }, { test.setting("ecs.colorError") .. "FF", test.setting("ecs.colorError") .. "FF" } },
      "an error, in the error colour")

    -- showing the console clears its badge, and an entry that comes while it shows counts nothing
    -- a click on the first console's tab, the first of its group's tab row, above the runner that shows there
    local rect = test.rect(runners[1])
    test.click(rect.x + 20, rect.y - 10)
    test.match(badges(), { "none", "1" }, "the shown console has no badge")
    test.call("console.add", "more", "error", nil, "game")
    test.match(badges(), { "none", "2" }, "an entry while it shows")

    -- a cleared console has nothing left to see
    test.call("console.clear")
    test.match(badges(), { "none", "none" }, "no badge once the entries are gone")
  end,
}
