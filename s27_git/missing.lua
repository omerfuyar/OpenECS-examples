-- What test_missing.lua runs in an OpenECS whose PATH has no git: the panel says so, tries one command, and none at a change of a file
return {
  preset = "preset.lua",
  run = function(test)
    local id
    for _, panel in ipairs(test.panels()) do
      id = panel.type == "git.view" and panel.id or id
    end
    local function state()
      return test.panel(id).test
    end
    local function idle()
      test.waitUntil(function()
        return state().idle
      end, 20, "the git panel's commands")
    end

    local temp = (os.getenv("TMPDIR") or os.getenv("TEMP") or "/tmp"):gsub("\\", "/"):gsub("/$", "")
    local root = ("%s/openecs-nogit-%d-%d/"):format(temp, os.time(), math.random(1000000))
    assert(test.call("fs.makeFolder", root))
    test.call("git.setFolder", root)
    idle()
    test.match({ state().git, state().rects.retry ~= nil, state().rects.make == nil }, { false, true, true }, "the panel says that git is missing")

    for i = 1, 3 do
      assert(test.call("fs.write", root .. i .. ".txt", "text"))
      test.wait(0.5)
    end
    idle()
    local box, rect = test.rect(id), state().rects.retry
    test.click(box.x + rect.x + rect.width / 2, box.y + rect.y + rect.height / 2)
    idle()
    test.match(state().git, false, "Look again finds none either")

    test.call("git.setFolder", "")
    test.call("fs.remove", root)
  end,
}
