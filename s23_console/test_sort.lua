-- a new console shows the newest entries first, from the setting console.sort; its Sort dropdown orders them by arrival either way,
-- by level or by source, each the newest first. The list stays at the edge where new entries come while it is there, and scrolled
-- elsewhere keeps the entry at its top in place as entries come
return {
  preset = "preset_sort.lua",
  run = function(test)
    local runner, log, logId
    for _, panel in ipairs(test.panels()) do
      if panel.type == "runner.panel" then
        runner = panel.id
      elseif panel.type == "console.log" then
        log, logId = test.rect(panel.id), panel.id
      end
    end
    local function console()
      return test.panel(logId).test
    end
    test.match(test.setting("console.sort"), "Newest first", "console.sort is Newest first by default")
    test.match(console().sort, "newest", "a new console shows the newest first")

    -- a run adds the info and the error, and the runner's warning comes after them
    local button = test.rect(runner)
    test.click(button.x + 30, button.y + 24)
    test.call("runner.warn")
    test.wait()
    -- whether an entry shows before another; the core may log lines of its own between them
    local function order(...)
      local places, last = {}, 0
      for i, text in ipairs(console().order) do
        places[text] = places[text] or i
      end
      for _, text in ipairs({ ... }) do
        if not places[text] or places[text] < last then
          return false
        end
        last = places[text]
      end
      return true
    end
    local INFO, ERROR, WARN = "Running main.lua\nstarted", "main.lua:3: attempt to call a nil value", "The runner warns."
    assert(order(WARN, ERROR, INFO), "the newest first: " .. table.concat(console().order, " | "))

    local function sort(choice)
      local dropdown = console().rects.sort
      test.click(log.x + dropdown.x + dropdown.width / 2, log.y + dropdown.y + dropdown.height / 2)
      local sorts = test.popup(1)
      assert(sorts, "the Sort dropdown opens its orders")
      test.click(sorts.x + 20, sorts.y + sorts.height * (choice * 2 - 1) / 8)
      test.wait()
    end
    sort(2)
    test.match(console().sort, "oldest", "Oldest first is chosen")
    test.match(test.setting("console.sort"), "Newest first", "a console's Sort does not change the setting")
    assert(order(INFO, ERROR, WARN), "the oldest first: " .. table.concat(console().order, " | "))
    sort(3)
    assert(order(ERROR, WARN, INFO), "by level, the worst first: " .. table.concat(console().order, " | "))
    sort(4)
    assert(order(ERROR, INFO, WARN), "by source, program before runner, each the newest first: " .. table.concat(console().order, " | "))
    sort(1)
    test.match(console().sort, "newest", "and Newest first again")

    -- at the top, the newest entries show as they come
    local clear = console().rects.clear
    test.click(log.x + clear.x + clear.width / 2, log.y + clear.y + clear.height / 2)
    test.match(console().chosen, nil, "no entry is chosen once they are gone")
    test.call("runner.many")
    test.wait(0.2)
    local list = log.y + 90
    test.click(log.x + 400, list)
    test.match(console().chosen, "entry 500", "at the top, the newest entry shows first")

    -- scrolled down, the entry at the top stays as entries come
    for _ = 1, 5 do
      test.wheel(log.x + 400, log.y + log.height / 2, -1)
      test.wait()
    end
    test.click(log.x + 400, list + 40)
    local read = console().chosen
    assert(read ~= "entry 500" and read ~= "entry 499", "the wheel scrolls down: " .. tostring(read))
    test.call("runner.many")
    test.wait(0.2)
    test.click(log.x + 400, list + 40)
    test.match(console().chosen, read, "the entry being read stays in place as newer ones come above it")

    -- back at the top, the newest show again
    for _ = 1, 300 do
      test.wheel(log.x + 400, log.y + log.height / 2, 10)
    end
    test.wait()
    test.call("runner.many")
    test.wait(0.2)
    test.click(log.x + 400, list)
    test.match(console().chosen, "entry 1500", "at the top again, the newest entry shows first")

    -- Oldest first shows the end, and stays there as entries come
    sort(2)
    test.call("runner.many")
    test.wait(0.2)
    test.click(log.x + 400, log.y + log.height - 20)
    test.match(console().chosen, "entry 2000", "the oldest first stays at its end as entries come")
  end,
}
