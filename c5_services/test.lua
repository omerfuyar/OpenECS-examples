-- both panels add to the same counter in C, which tells both of each change, and tally.reset sets it back; bonus adds from C through Lua; and
-- the counter and the switch go on while tally is disabled, whose functions they keep
return {
  preset = "preset.lua",
  run = function(test)
    local left, right = test.rect(1), test.rect(2)
    test.click(left.x + 20, left.y + 20)
    test.click(right.x + 20, right.y + 20)
    test.match(test.panel(2), { title = "Tally (2)" })
    test.match(test.panel(1), { title = "Tally (2)" }, "the kept callback")

    test.call("tally.reset")
    test.match(test.panel(2), { title = "Tally (0)" })
    test.click(left.x + 20, left.y + 20)
    test.match(test.panel(1), { title = "Tally (1)" })

    -- C calls tally's Lua function, which works, so no plugin reports an error
    test.call("bonus.give")
    test.match(test.panel(1), { title = "Tally (11)" })
    test.match(test.errors(), {}, "the errors")

    -- a test passes values to a function and gets its results, as a Lua plugin calls it: tally.addTo in Lua, which adds in C
    test.match({ test.call("tally.addTo", "clicks", 4) }, { 15 }, "tally.addTo's result")
    test.match(test.panel(1), { title = "Tally (15)" }, "the panels follow the counter")
    test.match(test.call("counter.get", "clicks"), 15, "counter.get's result")
    -- a function that no key runs, as it gives a value, runs with no values too
    test.match(test.call("tally.clicks"), 15, "tally.clicks's result")
    -- test.call lets the program run a pass, so its result is from before that pass: test.waitUntil asks a function that uses it again soon, also when
    -- nothing more happens (OpenECS DESIGN 17.5)
    local asked = 0
    test.waitUntil(function()
      test.match(test.call("tally.clicks"), 15, "tally.clicks's result, asked again")
      asked += 1
      return asked == 3
    end, 5, "a function that calls another")

    -- the tool's data folder is data/ in its folder of OpenECS's folder, the same from C and from Lua; a test's is in its own home
    -- (OpenECS DESIGN 16, 17.5), and it is made when it is first asked for
    -- the program's folder, which OpenECS knows, the same from C and from Lua, and a URL that each opens, which a test only logs; OpenECS's
    -- own folders are not there in a test
    test.match(test.call("counter.program"), test.call("tally.program"), "the program's folder from C and from Lua")
    test.match(test.call("tally.program"):sub(-1):find("[/\\]") ~= nil, true, "a folder ends with a separator")
    -- the examples' folder, which this example is in
    test.match(io.open(test.call("counter.examples") .. "c5_services/preset.lua") ~= nil, true, "the examples' folder from C")
    -- a test keeps its own folders, so it never runs fresh, from C and from Lua (OpenECS DESIGN 13.6)
    test.match({ test.call("counter.fresh"), test.call("tally.fresh") }, { false, false }, "a test does not run fresh")
    -- a plugin can tell that a test runs it, and whether the tool has the focus, which the system decides (OpenECS DESIGN 11.3)
    test.match({ test.call("counter.test"), test.call("tally.test") }, { true, true }, "a test tells that it is one")
    test.match(test.call("counter.focused"), test.call("tally.focused"), "the focus from C and from Lua")
    -- the tool's name, version and id are its preset's
    local tool = "Services 0.1.0 (openecs.example.services)"
    test.match({ test.call("counter.tool"), test.call("tally.tool") }, { tool, tool }, "the tool's name, version and id")

    local folder = test.call("tally.folder")
    test.match(test.call("counter.folder"), folder, "the data folder from C and from Lua")
    test.match(folder:sub(-#"/tools/openecs.example.services/data/"), "/tools/openecs.example.services/data/", "the tool's data folder")
    -- each run of a test has a home that no other has, which starts empty and goes at quit, so the file that an earlier run left is not there
    test.match(folder:match("(%x+)/data/OpenECS/tools/") ~= nil, true, "the test's own home: " .. folder)
    test.match(io.open(folder .. "kept.txt", "rb"), nil, "nothing is kept from an earlier test")
    local file = assert(io.open(folder .. "kept.txt", "wb"))
    file:write("kept")
    file:close()
    test.match(io.open(folder .. "kept.txt", "rb") ~= nil, true, "a file written in the data folder")

    -- the counter keeps tally's function, and C calls it at each change; while tally is disabled, the call runs nothing, so the counter counts
    -- and nothing fails. Enabled again, tally gives its function anew, in place of the old one, which went, so its panels follow. The switch
    -- does the same with a function that it keeps in Lua: tally hears that it is disabled, but not that it is enabled, as it does not run yet
    local function watchers()
      return { test.call("counter.watchers"), test.call("switch.watchers") }
    end
    test.match(watchers(), { 1, 2 }, "what watches the counter, and the switch, one of tally's own and one of bonus's that it gave on")
    test.call("switch.disable")
    test.wait()
    -- the core tells both, in C and in Lua, whose plugin is gone, so they let the functions go
    test.match(watchers(), { 0, 0 }, "what watches them while tally is disabled")
    test.match(test.call("counter.get", "switched"), 1, "tally heard that the switch disabled it")
    test.match(test.panel(1).fault, "the panel's type is missing", "a panel whose plugin is disabled")
    test.match(test.call("counter.add", "clicks", 2), 17, "the counter without tally")
    test.wait()
    test.match(test.errors(), {}, "the errors of a call to a disabled plugin's function")
    test.call("switch.enable")
    test.wait()
    test.match({ test.panel(1).title, test.panel(2).title }, { "Tally (17)", "Tally (17)" }, "the panels after tally is enabled")
    test.match(test.call("counter.get", "switched"), 1, "a function of a disabled plugin that a Lua plugin keeps runs nothing")
    test.match(watchers(), { 1, 2 }, "what watches them again")
    test.match(test.call("bonus.heard"), 0, "a C function that tally gave on to the switch runs nothing either, once tally was disabled")
    left = test.rect(1)
    test.click(left.x + 20, left.y + 20)
    test.match({ test.panel(1).title, test.call("counter.get", "clicks") }, { "Tally (18)", 18 }, "a click counts once")
    test.call("bonus.give")
    test.match(test.panel(2).title, "Tally (28)", "bonus works again too")
    test.match(test.errors(), {}, "the errors so far")

    -- an error in a function that the counter keeps is the plugin's that gave it, and the counter goes on
    test.call("switch.fail")
    test.match(test.call("counter.add", "clicks", 1), 29, "the counter with a function that fails")
    test.match(test.errors()[1]:match("^(%w+): .-(no luck)"), "switch", "whose error it is")
    test.match(#test.errors(), 1, "one error")
  end,
}
