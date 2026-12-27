-- the listener hears the ticker's ticks, also with a subscription it renews at each, counts its own panel opening, and hears its own event,
-- which carries a handle and bytes, and the event after it, whose handler frees a handle; it and a C plugin hear the log through ecs.logged;
-- the C panel draws again at each heard_c.poked, which its type's redrawOn names; and heard_c.marked carries an object of the C plugin's: one
-- that lives until Lua lets it go, one that the plugin lends and keeps, and one that no one gets, as it is gone already
return {
  preset = "preset.lua",
  run = function(test)
    test.wait(0.5) -- lets the program run, so the timer ticks

    local ticks, panels, greeted = test.panel(1).title:match("^Ticks (%d+), panels (%d+)(.*)$")
    assert(tonumber(ticks) >= 2, "ticks heard: " .. tostring(ticks))
    test.match(panels, "2", "panels opened, the listener and the C panel")
    test.match(greeted, ", greeted", "the event with a handle and bytes")

    -- the subscription that renews itself at each tick heard each tick once
    local state = test.panel(1).state
    test.match(state.renewed, state.ticks, "the ticks that the renewed subscription heard")

    -- a handler that collects a handle after an earlier event was delivered leaves that event's freed value alone
    test.match(state.noted, 1, "the event after the one with a handle")

    -- the log's lines come as ecs.logged, to Lua and to C alike, and a handler that logs does not hear its own line
    test.match(state.logged, 1, "the listener's warning, heard in Lua")
    test.match(state.echoed, 0, "the line that the Lua handler logged")
    test.match(test.panel(2).state, { heard = 1, echoed = 0 }, "the warning heard in C, and the line its handler logged")

    -- an idle panel draws nothing more; each emission of an event of redrawOn draws it again, also of one declared after the type
    local drawn = test.panel(2).state.drawn
    test.wait(0.2)
    test.match(test.panel(2).state.drawn, drawn, "the draws of an idle panel")
    test.call("heard_c.poke")
    test.wait()
    test.match(test.panel(2).state.drawn, drawn + 1, "the draws after heard_c.poked")
    test.match(test.errors(), {}, "the errors, with a name in redrawOn that nothing declares")

    -- a reloaded plugin registers its type again, and declares heard_c.poked again after it: the event still draws its panels
    local rect = test.rect(2)
    test.click(rect.x + 20, rect.y + 20)
    test.call("ecs.panel.reloadPlugin")
    test.wait()
    test.match(test.panel(2), { type = "heard_c.panel", fault = nil }, "the C panel after its plugin reloaded")
    drawn = test.panel(2).state.drawn
    test.call("heard_c.poke")
    test.wait()
    test.match(test.panel(2).state.drawn, drawn + 1, "the draws after heard_c.poked, once the plugin reloaded")

    -- an event gives Lua an object of the C plugin's, which lives as long as Lua keeps its handle, and is destroyed once when Lua lets it go
    test.call("heard_c.send", 7)
    test.wait()
    test.match({ test.call("listener.marked"), test.call("heard_c.marks") }, { "7", 1 }, "the mark that the event gave")
    test.call("listener.unmark")
    test.match({ test.call("listener.marked"), test.call("heard_c.marks") }, { "", 0 }, "the mark, once Lua let it go")

    -- a mark that its plugin frees, or that it forgets and frees itself, while the event waits, is not there when the event is delivered
    for gone, forget in ipairs({ false, true }) do
      test.call("heard_c.sendGone", forget)
      test.wait()
      test.match({ test.panel(1).state.missing, test.call("heard_c.marks") }, { gone, 0 }, "a mark that is gone before the event is delivered")
    end

    -- one that its plugin frees while Lua keeps the handle: the next use of the handle is a mistake that the core reports, not a crash
    test.call("heard_c.send", 8)
    test.wait()
    test.call("heard_c.forget")
    test.match(pcall(test.call, "listener.marked"), false, "a use of a handle whose object is gone")
    test.match(test.misuses(), { "bad argument #1 to 'number' (the object of this handle is gone)" }, "what the core says of it")
    test.match(test.call("heard_c.marks"), 0, "every mark is gone")
    test.call("listener.unmark")

    -- a mark that the event lends stays the plugin's: it is there when Lua let its handle go, and Lua's handle is gone once the plugin frees it
    test.call("heard_c.lend", 9)
    test.wait()
    test.match(test.call("listener.marked"), "9", "the lent mark")
    test.call("listener.unmark")
    test.match(test.call("heard_c.marks"), 1, "the lent mark, once Lua let it go")
    test.call("heard_c.free")
    test.match(test.call("heard_c.marks"), 0, "the lent mark, once its plugin freed it")

    -- an event that waits still carries a lent mark, though Lua's collector takes the last handle of it meanwhile
    test.call("heard_c.lend", 10)
    test.wait()
    test.call("listener.again")
    test.wait()
    test.match({ test.call("listener.marked"), test.call("heard_c.marks") }, { "10", 1 }, "a mark that was lent and is given")
    test.call("listener.unmark")
    test.match(test.call("heard_c.marks"), 0, "a given mark, once Lua let it go")

    -- the same while Lua still keeps the handle that the plugin lent: the mark is Lua's from then on
    test.call("heard_c.lend", 11)
    test.wait()
    test.call("heard_c.give")
    test.wait()
    test.match({ test.call("listener.marked"), test.call("heard_c.marks") }, { "11 11", 1 }, "one mark, lent and then given")
    test.call("listener.unmark")
    test.match(test.call("heard_c.marks"), 0, "the mark, once Lua let both go")

    -- a mark given again while Lua's collector takes its last handle lives on with the new one, and is freed once
    assert(test.call("listener.churn", 20000) > 0, "marks were given again")
    test.match(test.call("heard_c.marks"), 0, "the marks that nothing kept")

    -- a reload loads the C plugin's library anew, also while ecs.reloadPlugins is off, so its variables start from nothing: its panel, which
    -- comes back, has drawn once or twice, and not once more than before
    for _ = 1, 5 do
      test.call("heard_c.poke")
      test.wait()
    end

    drawn = test.panel(2).state.drawn
    local rect = test.rect(2)
    test.click(rect.x + rect.width / 2, rect.y + rect.height / 2)
    test.call("ecs.panel.reloadPlugin")
    test.wait(0.2)
    test.match(test.panel(2).type, "heard_c.panel", "the reloaded plugin's panel")
    test.match(test.session().enabled, nil, "the session names what the user enabled, and not what a reload did")
    assert(test.panel(2).state.drawn < drawn, ("the panel drew %d times before the reload, and says %d after it"):format(drawn, test.panel(2).state.drawn))

    -- the plugin's own thread runs until the program ends, and what it sends to the main thread as it ends still runs: a Debug build fails when
    -- what it frees is left
    assert(test.call("heard_c.watch"), "the plugin's thread runs")

    -- the program ends while Lua keeps the handle of a lent mark, which the plugin frees
    test.call("heard_c.lend", 12)
    test.wait()
    test.match(test.call("listener.marked"), "12", "a mark that is lent when the program ends")
  end,
}
