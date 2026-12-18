-- the Git panel on a repository that the test makes in a temporary folder, as a user does: Make a repository with a remote's URL, a commit
-- of the ticked files, a push, a pull of another clone's commit, a pull that stops on a conflict and its resolution, a new branch, and a
-- switch whose changes clash, aborted and then resolved; the files panel marks each change; editor_c, in C, gives the handlers that save
-- its files before a commit and open a file at a double click

return {
  preset = "preset.lua",
  run = function(test)
    local function idOf(type)
      for _, panel in ipairs(test.panels()) do
        if panel.type == type then
          return panel.id
        end
      end
    end
    local gitPanel, filesPanel = idOf("git.view"), idOf("files.tree")
    local function state()
      return test.panel(gitPanel).test
    end
    -- git runs beside the tool, and the panel reads what it wrote from a timer, so the test waits until no command runs or waits
    local function idle()
      test.waitUntil(function()
        return state().idle
      end, 20, "the git panel's commands")
    end
    local function click(id, count)
      local box, rect = test.rect(gitPanel), state().rects[id]
      assert(rect, "The Git panel shows no " .. id)
      for _ = 1, count or 1 do
        test.click(box.x + rect.x + rect.width / 2, box.y + rect.y + rect.height / 2)
      end
    end
    -- a button that asks first: the dialog waits for the test, which presses its first button
    local function clickAndAnswer(id, expected)
      click(id)
      test.waitUntil(function()
        return test.dialog() ~= nil
      end, 20, "the question of " .. id)
      if expected then
        test.match(test.dialog(), expected, "the question of " .. id)
      end
      test.key("Return")
      idle()
    end
    local function typeInto(id, text)
      click(id)
      test.key("Ctrl+A")
      test.text(text)
    end
    -- the tabs, Changes, Incoming, History and Branches: a click on the first, then Right to the others
    local function tab(number)
      local box, rect = test.rect(gitPanel), state().rects.tabs
      test.click(box.x + rect.x + 8, box.y + rect.y + rect.height / 2)
      for _ = 2, number do
        test.key("Right")
      end
      test.match(state().tab, number, "the tab")
    end
    local function write(path, text)
      assert(test.call("fs.write", path, text))
    end
    -- git in a terminal, for the other clone and the settings that a commit needs
    local function git(folder, ...)
      local out, code = test.call("process.run", { "git", ... }, folder, {}, "")
      assert(code == 0, out)
      return out
    end
    local function identify(folder)
      git(folder, "config", "user.name", "Tester")
      git(folder, "config", "user.email", "tester@example.com")
      git(folder, "config", "commit.gpgsign", "false")
      -- git for Windows writes CRLF line ends at a checkout unless told not to, and the test compares the files' bytes
      git(folder, "config", "core.autocrlf", "false")
    end
    local function refresh()
      test.call("git.refresh")
      idle()
    end
    local function letters()
      local list = {}
      for _, change in ipairs(state().changes) do
        list[change.path] = change.letter
      end
      return list
    end

    -- a folder of its own, outside any repository, that the test removes at its end
    local temp = (os.getenv("TMPDIR") or os.getenv("TEMP") or "/tmp"):gsub("\\", "/"):gsub("/$", "")
    local root = ("%s/openecs-git-%d-%d/"):format(temp, os.time(), math.random(1000000))
    local work, remote, other = root .. "game/", root .. "remote.git", root .. "other/"
    assert(test.call("fs.makeFolder", work .. "src"))
    write(work .. ".gitignore", "*.tmp\n")
    write(work .. "notes.txt", "one\n")
    write(work .. "src/main.lua", "print('hi')\n")
    git(root, "init", "-q", "--bare", remote)

    -- no repository: Make a repository, with the remote's URL, runs git init and keeps the .gitignore
    test.call("files.setFolder", work)
    test.call("git.setFolder", work)
    idle()
    test.match(state(), { found = false, git = true }, "the folder is in no repository")
    typeInto("url", remote)
    click("make")
    idle()
    test.match(state(), { found = true, changes = { { path = ".gitignore", letter = "?" }, { path = "notes.txt", letter = "?" }, { path = "src/main.lua", letter = "?" } } },
      "Make a repository shows the new files, ticked")
    test.match(test.call("fs.read", work .. ".gitignore"), "*.tmp\n", "git init keeps the .gitignore")
    identify(work)

    -- the files panel marks each new file with its letter, and a folder that holds one with a dot
    test.match(test.panel(filesPanel).test.marks, { ["notes.txt"] = "?", src = "•" }, "the files panel's marks")

    -- a commit of the ticked files: src/main.lua unticked stays a change
    click("tick:src/main.lua")
    -- Commit waits for a message: a click before one commits nothing, and its tooltip says why (OpenECS-std DESIGN 35)
    click("commit")
    idle()
    test.match(state().history, {}, "Commit is dimmed without a message")
    local box, rect = test.rect(gitPanel), state().rects.commit
    test.move(box.x + rect.x + rect.width / 2, box.y + rect.y + rect.height / 2)
    test.waitUntil(function()
      return test.tooltip() ~= nil
    end, 4, "Commit's tooltip")
    test.match(test.tooltip().text, "Write what changed in the message first", "Commit's tooltip says why it is dimmed")
    typeInto("message", "First")
    click("commit")
    idle()
    test.match({ state().history, state().changes }, { { "First" }, { { path = "src/main.lua", letter = "?", ticked = false } } }, "Commit commits the ticked files")
    click("all")
    typeInto("message", "Main")
    click("commit")
    idle()
    test.match({ state().history, #state().changes }, { { "Main", "First" }, 0 }, "and the rest after it")
    test.match(test.panel(filesPanel).test.marks, {}, "a commit takes the marks away")
    local main = state().branch

    -- a remote's URL that holds a user and a password: Add remote sets it, and the line it gives the console shows the URL without them
    -- (OpenECS-std DESIGN 35)
    git(work, "remote", "remove", "origin")
    test.call("git.refresh")
    idle()
    tab(2)
    typeInto("url", "https://me:secret@example.invalid/game.git")
    click("setUrl")
    idle()
    test.match(state().notice, "The remote origin is https://example.invalid/game.git.", "Add remote's line leaves out the URL's password")
    git(work, "remote", "set-url", "origin", remote)
    test.call("git.refresh")
    idle()

    -- the first push makes the remote branch, which pulls come from
    tab(2)
    click("push")
    idle()
    test.match(state(), { upstream = "origin/" .. main, ahead = 0 }, "Push sends the branch")

    -- another clone's commit: Fetch shows it, and Pull brings it
    git(root, "clone", "-q", "-c", "core.autocrlf=false", remote, other)
    identify(other)
    write(other .. "notes.txt", "one\ntwo\n")
    git(other, "commit", "-q", "-am", "Second")
    git(other, "push", "-q")
    click("fetch")
    idle()
    test.match(state().behind, 1, "Fetch shows the commit to pull")
    click("pull")
    idle()
    test.match({ state().behind, state().history[1], test.call("fs.read", work .. "notes.txt") }, { 0, "Second", "one\ntwo\n" }, "Pull brings it")

    -- the tool's unsaved files, which editor_c keeps in C: Save and commit saves them through its handler, and the commit takes them
    tab(1)
    test.call("editor_c.edit", "notes.txt", "one\ntwo\nthree\n")
    typeInto("message", "Third")
    clickAndAnswer("commit", { buttons = { "Save and commit", "Commit without them", "Cancel" } })
    test.match({ state().history[1], #state().changes, test.call("editor_c.seen") }, { "Third", 0, { saves = 1, unsaved = 0 } }, "Save and commit")

    -- a change marks its file, Discard asks and takes it back, and a double click opens a file with the tool's handler
    write(work .. "notes.txt", "changed\n")
    write(work .. "new.txt", "new\n")
    refresh()
    test.match(letters(), { ["new.txt"] = "?", ["notes.txt"] = "M" }, "the changes")
    test.match(test.panel(filesPanel).test.marks, { ["new.txt"] = "?", ["notes.txt"] = "M" }, "and their marks")
    clickAndAnswer("discard:notes.txt", { buttons = { "Discard", "Cancel" } })
    test.match(test.call("fs.read", work .. "notes.txt"), "one\ntwo\nthree\n", "Discard takes the change back")
    local box, tick = test.rect(gitPanel), state().rects["tick:new.txt"]
    test.click(box.x + tick.x + tick.width + 60, box.y + tick.y + tick.height / 2)
    test.click(box.x + tick.x + tick.width + 60, box.y + tick.y + tick.height / 2)
    test.match(test.call("editor_c.seen").opened, "new.txt", "a double click opens the file")
    clickAndAnswer("discard:new.txt")
    test.match(test.call("fs.info", work .. "new.txt"), nil, "a new file goes to the trash")

    -- a pull that stops on a conflict: Keep mine resolves the file, and Commit commits the merge
    write(other .. "notes.txt", "theirs\n")
    git(other, "pull", "-q", "--no-rebase")
    git(other, "commit", "-q", "-am", "Theirs")
    git(other, "push", "-q")
    write(work .. "notes.txt", "mine\n")
    refresh()
    typeInto("message", "Mine")
    click("commit")
    idle()
    tab(2)
    click("fetch")
    idle()
    click("pull")
    idle()
    test.match(state(), { conflicts = { "notes.txt" }, merging = true }, "the pull stops on a conflict")
    test.match(test.panel(filesPanel).test.marks, { ["notes.txt"] = "U" }, "the conflict's mark")
    click("mine:notes.txt")
    idle()
    test.match({ state().conflicts, test.call("fs.read", work .. "notes.txt") }, { {}, "mine\n" }, "Keep mine keeps the branch's side")
    tab(1)
    click("commit")
    idle()
    test.match(state(), { merging = false, ahead = 3 }, "Commit commits the merge, with git's message: the unpushed Third, Mine and the merge")

    -- a new branch with a commit of its own, then back to the first
    tab(4)
    typeInto("branchName", "feature")
    click("newBranch")
    idle()
    test.match(state(), { branch = "feature" }, "New branch switches to it")
    write(work .. "notes.txt", "feature\n")
    refresh()
    tab(1)
    typeInto("message", "Feature")
    click("commit")
    idle()
    tab(4)
    click("switch:" .. main)
    idle()
    test.match({ state().branch, test.call("fs.read", work .. "notes.txt") }, { main, "mine\n" }, "Switch switches")

    -- a switch whose uncommitted change clashes with the branch: Abort goes back with the change; again, Take theirs takes the branch's side
    write(work .. "notes.txt", "local\n")
    refresh()
    clickAndAnswer("switch:feature", { buttons = { "Switch", "Cancel" } })
    test.match(state(), { branch = "feature", conflicts = { "notes.txt" }, switching = main }, "the switch stops on a conflict")
    clickAndAnswer("abort")
    test.match({ state().branch, state().conflicts, letters(), test.call("fs.read", work .. "notes.txt") }, { main, {}, { ["notes.txt"] = "M" }, "local\n" },
      "Abort goes back with the change")
    clickAndAnswer("switch:feature")
    click("theirs:notes.txt")
    idle()
    test.match({ state().branch, state().conflicts, state().switching == nil, #state().changes, test.call("fs.read", work .. "notes.txt") },
      { "feature", {}, true, 0, "feature\n" }, "Take theirs takes the branch's side, and the switch ends")
    test.match(git(work, "stash", "list"), "", "and its stash goes")

    -- History lists the commits, newest first, and a click on one lists its files
    tab(3)
    local list = state().rects.history
    test.click(test.rect(gitPanel).x + list.x + 40, test.rect(gitPanel).y + list.y + 12)
    idle()
    test.match({ state().history[1], state().files }, { "Feature", { { letter = "M", path = "notes.txt" } } }, "History lists a commit's files")

    test.call("git.setFolder", "")
    test.call("files.setFolder", "")
    test.call("fs.remove", root)
  end,
}
