-- the Git panel on a repository that the test makes in a temporary folder, as a user does: Make a repository with a remote's URL, the
-- changes as a tree of folders, a commit of the ticked files, a push, a pull of another clone's commit, a pull that stops on a conflict and
-- its resolution, a new branch, and a switch whose changes clash, aborted and then resolved; where Push sends a branch; .gitignore from a
-- change's menu; files that the tool merges, and the values to choose of what both sides changed; and Settings: the identity, the remotes,
-- the upstream, the options, every setting, and submodules; the files panel marks each change; editor_c, in C, gives the handlers that save
-- its files before a commit and open a file at a double click, and the merger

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
    -- a right click on a row of the Changes tree opens its menu, where the test chooses entries by their labels
    local function menu(id, ...)
      local box, rect = test.rect(gitPanel), state().rects["changes:" .. id]
      assert(rect, "The Changes tree shows no " .. id)
      test.click(box.x + rect.x + 60, box.y + rect.y + rect.height / 2, 3)
      assert(test.menu(), "a right click on " .. id .. " opens a menu")
      for _, label in ipairs({ ... }) do
        test.choose(label)
      end
    end
    -- the tooltip of an element, which says why a dimmed one waits
    local function tooltip(id)
      local box, rect = test.rect(gitPanel), state().rects[id]
      assert(rect, "The Git panel shows no " .. id)
      test.move(box.x + 1, box.y + 1)
      test.move(box.x + rect.x + rect.width / 2, box.y + rect.y + rect.height / 2)
      test.waitUntil(function()
        return test.tooltip() ~= nil
      end, 4, "the tooltip of " .. id)
      return test.tooltip().text
    end
    -- a button that asks first: the dialog waits for the test, which presses its first button, after what the test does before
    local function clickAndAnswer(id, expected, before)
      click(id)
      test.waitUntil(function()
        return test.dialog() ~= nil
      end, 20, "the question of " .. id)
      if expected then
        test.match(test.dialog(), expected, "the question of " .. id)
      end
      if before then
        before()
      end
      test.key("Return")
      idle()
    end
    local function typeInto(id, text)
      click(id)
      test.key("Ctrl+A")
      test.text(text)
    end
    -- the tabs, Changes, Remote, History and Branches: a click on the first, then Right to the others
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
    -- the files panel follows the folder by itself, so the test waits until it shows the marks
    local function marks(expected, what)
      test.waitUntil(function()
        return (pcall(test.match, test.panel(filesPanel).test.marks, expected, what))
      end, 5, what)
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
    marks({ ["notes.txt"] = "?", src = "•" }, "the files panel's marks")

    -- the changes are a tree of folders, folders first: a folder's tick unticks every file in it
    test.match(state().tree, { "/ src", "  ? main.lua", "? .gitignore", "? notes.txt" }, "the Changes tree")
    click("changes:src/:arrow")
    test.match(state().tree, { "/ src", "? .gitignore", "? notes.txt" }, "a folder's arrow closes it")
    click("changes:src/:arrow")

    -- a commit of the ticked files: src/main.lua unticked stays a change
    click("changes:src/:tick")
    -- Commit waits for a message: a click before one commits nothing, and its tooltip says why (OpenECS-std DESIGN 35)
    click("commit")
    idle()
    test.match(state().history, {}, "Commit is dimmed without a message")
    test.match(tooltip("commit"), "Write what changed in the message first", "Commit's tooltip says why it is dimmed")
    -- and for a ticked file
    typeInto("message", "First")
    click("all")
    click("all")
    test.match(tooltip("commit"), "Tick the files to commit first", "without a ticked file, it says so")
    click("all")
    click("changes:src/:tick")
    click("commit")
    idle()
    test.match({ state().history, state().changes }, { { "First" }, { { path = "src/main.lua", letter = "?", ticked = false } } }, "Commit commits the ticked files")
    click("all")
    typeInto("message", "Main")
    click("commit")
    idle()
    test.match({ state().history, #state().changes }, { { "Main", "First" }, 0 }, "and the rest after it")
    marks({}, "a commit takes the marks away")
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
    marks({ ["new.txt"] = "?", ["notes.txt"] = "M" }, "and their marks")
    clickAndAnswer("changes:notes.txt:discard", { buttons = { "Discard", "Cancel" } })
    test.match(test.call("fs.read", work .. "notes.txt"), "one\ntwo\nthree\n", "Discard takes the change back")
    local box, row = test.rect(gitPanel), state().rects["changes:new.txt"]
    test.click(box.x + row.x + 60, box.y + row.y + row.height / 2)
    test.click(box.x + row.x + 60, box.y + row.y + row.height / 2)
    test.match(test.call("editor_c.seen").opened, "new.txt", "a double click opens the file")
    clickAndAnswer("changes:new.txt:discard")
    test.match(test.call("fs.info", work .. "new.txt"), nil, "a new file goes to the trash")

    -- a pull that stops on a conflict: Keep mine resolves the file, and Commit commits the merge
    write(other .. "notes.txt", "theirs\n")
    write(other .. "src/theirs.lua", "theirs\n")
    git(other, "pull", "-q", "--no-rebase")
    git(other, "add", "-A")
    git(other, "commit", "-q", "-m", "Theirs")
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
    marks({ ["notes.txt"] = "U", src = "•" }, "the conflict's mark")
    test.match({ tooltip("mine:notes.txt"), tooltip("theirs:notes.txt") },
      { "Keep your branch's version, and drop the pulled one", "Take the pulled version, and drop your branch's" }, "what each side keeps")
    -- the merge's commit takes what the pull brought, so that is ticked, and Discard waits for it, or it would undo the others' work; the
    -- user's own change stays out of the commit, and Discard works on it
    write(work .. "own.txt", "own\n")
    refresh()
    tab(1)
    test.match(state().changes, { { path = "own.txt", letter = "?", ticked = false }, { path = "src/theirs.lua", letter = "A", ticked = true } }, "a merge's changes")
    local waits = "Commit the merge first: these changes came with the pull, and discarding them would undo them for everyone"
    test.match(tooltip("changes:src/theirs.lua:discard"), waits, "Discard says why it waits")
    click("changes:src/theirs.lua:discard")
    click("changes:src/:discard")
    test.match(test.dialog(), nil, "and asks nothing")
    menu("src/theirs.lua")
    test.match(test.menu()[2], { label = "Discard", enabled = false }, "the menu's Discard waits too")
    test.key("Escape")
    clickAndAnswer("changes:own.txt:discard", { buttons = { "Discard", "Cancel" } })
    test.match(letters(), { ["src/theirs.lua"] = "A" }, "the user's own change is discarded")
    test.match(tooltip("commit"), "Resolve the conflicts first", "Commit waits for the conflicts")
    click("mine:notes.txt")
    idle()
    test.match({ state().conflicts, test.call("fs.read", work .. "notes.txt") }, { {}, "mine\n" }, "Keep mine keeps the branch's side")
    click("commit")
    idle()
    test.match(state(), { merging = false, ahead = 3 }, "Commit commits the merge, with git's message: the unpushed Third, Mine and the merge")
    test.match({ letters(), git(work, "show", "HEAD:src/theirs.lua") }, { {}, "theirs\n" }, "with what the pull brought")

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
    test.match({ tooltip("mine:notes.txt"), tooltip("theirs:notes.txt") },
      { "Keep your uncommitted version, and drop the branch's", "Take the branch's version, and drop your uncommitted one" }, "what each side keeps")
    -- a stash that a terminal made since is not the switch's, so Abort leaves it and the files alone
    clickAndAnswer("abort", nil, function()
      local another = git(work, "commit-tree", "-p", "HEAD", "-p", "HEAD~1", "-m", "another", "HEAD^{tree}"):gsub("%s", "")
      git(work, "stash", "store", "-m", "another", another)
    end)
    test.match({ state().branch, state().notice }, { "feature", "Another stash was made after the switch, so Abort would bring back other changes. Nothing was changed." },
      "Abort does not take another stash")
    git(work, "stash", "drop", "-q")
    refresh()
    clickAndAnswer("abort")
    test.match({ state().branch, state().conflicts, letters(), test.call("fs.read", work .. "notes.txt") }, { main, {}, { ["notes.txt"] = "M" }, "local\n" },
      "Abort goes back with the change")
    clickAndAnswer("switch:feature")
    click("theirs:notes.txt")
    idle()
    test.match({ state().branch, state().conflicts, state().switching == nil, #state().changes, test.call("fs.read", work .. "notes.txt") },
      { "feature", {}, true, 0, "feature\n" }, "Take theirs takes the branch's side, and the switch ends")
    test.match(git(work, "stash", "list"), "", "and its stash goes")

    -- a switch from a commit, without a branch, goes back to the commit
    git(work, "switch", "-q", "--detach", main)
    write(work .. "notes.txt", "local\n")
    refresh()
    clickAndAnswer("switch:feature")
    test.match(state(), { branch = "feature", conflicts = { "notes.txt" } }, "the switch from a commit stops on a conflict")
    clickAndAnswer("abort")
    test.match({ state().branch, letters(), git(work, "rev-parse", "HEAD") == git(work, "rev-parse", main) }, { nil, { ["notes.txt"] = "M" }, true }, "Abort goes back to the commit")
    git(work, "checkout", "-q", "--", "notes.txt")

    -- where Push sends a branch: one that follows no remote branch goes to origin, among several remotes, and follows its new branch there
    git(work, "switch", "-q", "feature")
    git(work, "remote", "add", "backup", root .. "backup.git")
    refresh()
    tab(2)
    test.match({ state().upstream, state().pushTo, state().ahead }, { nil, "origin/feature", 4 }, "a branch that follows none has every commit to push that no remote has")
    test.match(tooltip("push"), "Push local commits to origin/feature", "Push says where the commits go")
    click("push")
    idle()
    test.match({ state().upstream, state().ahead, state().notice }, { "origin/feature", 0, "Pushed to origin/feature." }, "Push makes the branch, which is followed then")
    -- one that follows a branch of another name goes to that, which git push alone refuses
    git(work, "switch", "-q", "-c", "topic", "--track", "origin/" .. main)
    git(work, "commit", "-q", "--allow-empty", "-m", "Topic")
    refresh()
    test.match(state(), { branch = "topic", upstream = "origin/" .. main, pushTo = "origin/" .. main, ahead = 1 }, "a branch that follows one of another name")
    click("push")
    idle()
    test.match({ state().ahead, git(remote, "log", "-1", "--format=%s", main) }, { 0, "Topic\n" }, "Push sends it there")
    -- and one that follows a branch of this repository goes to origin, and follows it still
    git(work, "switch", "-q", "-c", "local", "--track", "feature")
    refresh()
    test.match(state(), { upstream = "feature", pushTo = "origin/local" }, "a branch that follows one of this repository")
    git(work, "switch", "-q", "feature")
    git(work, "branch", "-q", "-D", "local", "topic")
    git(work, "remote", "remove", "backup")
    refresh()

    -- History lists the commits, newest first, and a click on one lists its files below, in view however many commits there are
    for i = 1, 30 do
      git(work, "commit", "-q", "--allow-empty", "-m", "Empty " .. i)
    end
    git(work, "commit", "-q", "--allow-empty", "-m", "Last")
    git(work, "revert", "-n", "HEAD~31")
    git(work, "commit", "-q", "-m", "Back")
    refresh()
    tab(3)
    local panel, list = test.rect(gitPanel), state().rects.history
    test.click(panel.x + list.x + 40, panel.y + list.y + 12)
    idle()
    test.match({ state().history[1], state().files }, { "Back", { { letter = "M", path = "notes.txt" } } }, "History lists a commit's files")
    local shown = state().rects.commitFiles
    test.match({ shown.y >= list.y, shown.y + shown.height <= panel.height }, { true, true }, "the files show below the commits, in view")
    git(work, "reset", "-q", "--hard", "HEAD~32")
    refresh()
    test.match(state().history[1], "Feature", "the history follows HEAD")

    -- deeper folders: each a row of its own; a folder ticked in part ticks every file in it at a click
    tab(1)
    assert(test.call("fs.makeFolder", work .. "src/lib/deep"))
    write(work .. "src/lib/deep/a.lua", "a\n")
    write(work .. "src/b.lua", "b\n")
    refresh()
    test.match(state().tree, { "/ src", "  / lib", "    / deep", "      ? a.lua", "  ? b.lua" }, "a folder in a folder is a row of its own")
    click("changes:src/lib/deep/a.lua:tick")
    test.match(letters(), { ["src/b.lua"] = "?", ["src/lib/deep/a.lua"] = "?" }, "the changes")
    test.match(state().changes, { { path = "src/b.lua", ticked = true }, { path = "src/lib/deep/a.lua", ticked = false } }, "a file's tick")
    click("changes:src/:tick")
    test.match(state().changes, { { ticked = true }, { ticked = true } }, "a folder ticked in part ticks every file in it")
    click("changes:src/:tick")
    test.match(state().changes, { { ticked = false }, { ticked = false } }, "and a folder ticked whole unticks them")
    clickAndAnswer("changes:src/lib/:discard", { title = "Discard src/lib/deep/a.lua" })
    test.match(letters(), { ["src/b.lua"] = "?" }, "a folder's Discard discards every change in it")

    -- a folder with changes of every kind, more than the panel shows: the message and Commit stay in place while the tree scrolls, and Discard
    -- takes each back, the changed and removed files to the last commit, and the added and new ones to the trash
    write(work .. "src/main.lua", "changed\n")
    assert(test.call("fs.remove", work .. "src/theirs.lua"))
    write(work .. "src/added.lua", "added\n")
    git(work, "add", "--", "src/added.lua")
    for i = 1, 60 do
      write(work .. ("src/new%d.lua"):format(i), "new\n")
    end
    refresh()
    test.match({ #state().changes, letters()["src/main.lua"], letters()["src/theirs.lua"], letters()["src/added.lua"] }, { 64, "M", "D", "A" }, "changes of every kind")
    local panel, before = test.rect(gitPanel), state().rects
    test.wheel(panel.x + 60, panel.y + panel.height - 30, -10)
    local after = state().rects
    test.match({ after.message.y, after.commit.y, after["changes:src/"] == nil or after["changes:src/"].y < before["changes:src/"].y }, { before.message.y, before.commit.y, true },
      "only the tree scrolls")
    test.wheel(panel.x + 60, panel.y + panel.height - 30, 10)
    clickAndAnswer("changes:src/:discard", { title = "Discard src/" })
    test.match({ letters(), test.call("fs.read", work .. "src/main.lua"), test.call("fs.read", work .. "src/theirs.lua"), test.call("fs.info", work .. "src/added.lua") },
      { {}, "print('hi')\n", "theirs\n", nil }, "Discard of a folder")
    write(work .. "src/b.lua", "b\n")
    refresh()
    click("changes:src/b.lua:tick")

    -- .gitignore from a change's menu: a file's ending, a folder, and a file that the repository holds, which leaves it after a question
    assert(test.call("fs.makeFolder", work .. "cache"))
    write(work .. "debug.log", "log\n")
    write(work .. "cache/x.bin", "x\n")
    refresh()
    menu("debug.log", "Add to .gitignore", "All .log files")
    idle()
    menu("cache/", "Add to .gitignore", "This folder")
    idle()
    test.match({ test.call("fs.read", work .. ".gitignore"), letters() }, { "*.tmp\n*.log\n/cache/\n", { ["src/b.lua"] = "?" } },
      "Add to .gitignore adds a line, and the files go from the changes")
    write(work .. "notes.txt", "ignored\n")
    refresh()
    menu("notes.txt", "Add to .gitignore")
    test.choose("This file")
    test.waitUntil(function()
      return test.dialog() ~= nil
    end, 20, "the question of a tracked file")
    test.match(test.dialog(), { buttons = { "Ignore", "Cancel" } }, "a file of the repository asks first")
    test.key("Return")
    idle()
    test.match({ test.call("fs.read", work .. ".gitignore"), letters(), test.call("fs.read", work .. "notes.txt") },
      { "*.tmp\n*.log\n/cache/\n/notes.txt\n", { [".gitignore"] = "M", ["notes.txt"] = "D", ["src/b.lua"] = "?" }, "ignored\n" },
      "it leaves the repository at the next commit, and stays on the disk")
    typeInto("message", "Ignore notes")
    click("commit")
    idle()
    test.match({ state().history[1], letters(), git(work, "ls-files", "--", "notes.txt"), test.call("fs.read", work .. "notes.txt") },
      { "Ignore notes", { ["src/b.lua"] = "?" }, "", "ignored\n" }, "Commit takes the ignored file out, and leaves the unticked file a change")

    -- an ending is a name, not a pattern: the ignored one takes no other files out of the repository
    write(work .. "one.t[1]", "one\n")
    write(work .. "two.t1", "two\n")
    git(work, "add", "--", "one.t[1]", "two.t1")
    git(work, "commit", "-q", "-m", "Endings")
    write(work .. "one.t[1]", "changed\n")
    refresh()
    menu("one.t[1]", "Add to .gitignore")
    test.choose("All .t[1] files")
    test.waitUntil(function()
      return test.dialog() ~= nil
    end, 20, "the question of the ending")
    test.key("Return")
    idle()
    test.match({ letters(), git(work, "ls-files", "--", "two.t1") }, { { [".gitignore"] = "M", ["one.t[1]"] = "D", ["src/b.lua"] = "?" }, "two.t1\n" }, "All files of an ending")
    test.match({ test.call("fs.read", work .. ".gitignore"):match("[^\n]*\n$"), git(work, "check-ignore", "--no-index", "one.t[1]", "two.t1") }, { "*.t[[]1]\n", "one.t[1]\n" },
      "the line ignores that ending alone")
    git(work, "reset", "-q", "--hard", "HEAD~1")

    -- the panel follows the folder while it keeps changing, as a build's log grows, at least every two seconds
    write(work .. "late.txt", "late\n")
    local lines = 0
    test.waitUntil(function()
      lines += 1
      write(work .. "grows.log", ("line\n"):rep(lines))
      return letters()["late.txt"] == "?"
    end, 6, "a new file in a folder that keeps changing")
    assert(test.call("fs.remove", work .. "late.txt"))
    assert(test.call("fs.remove", work .. "grows.log"))
    refresh()
    -- and git's own files, as a terminal's switch and branch change none of the folder's
    local before = state().branch
    git(work, "switch", "-q", "-c", "terminal")
    test.waitUntil(function()
      return state().branch == "terminal"
    end, 6, "a switch in a terminal")
    git(work, "switch", "-q", before)
    git(work, "branch", "-q", "-D", "terminal")
    test.waitUntil(function()
      return state().branch == before and not table.concat(state().branches, " "):find("terminal")
    end, 6, "a branch that a terminal deleted")
    idle()

    -- .gitignore opens in the code editor, made first when it is not there
    assert(test.call("fs.remove", work .. ".gitignore"))
    click("gitignore")
    test.match({ test.call("editor_c.seen").opened, test.call("fs.read", work .. ".gitignore") }, { ".gitignore", "" }, ".gitignore opens, made empty")
    git(work, "checkout", "-q", "--", ".gitignore")
    refresh()

    -- Settings shows in place of the tabs, and Back goes back; what it shows is read while it shows, and an entry of .gitmodules without a path,
    -- which git leaves out, is no submodule
    write(work .. ".gitmodules", "[submodule \"nowhere\"]\n\turl = https://example.invalid/nowhere.git\n")
    test.match(state().config, {}, "Settings is not read before it shows")
    click("settings")
    idle()
    test.match({ state().config["remote.origin.url"], state().submodules }, { remote, {} }, "the repository's settings")
    assert(state().rects.addSubmodule, "Settings shows its submodules")
    assert(test.call("fs.remove", work .. ".gitmodules"))
    test.match(state().settings, true, "Settings shows the repository's settings")
    test.match(state().rects.settings, nil, "Settings has no Settings button")

    -- the identity: a name of this repository's own, which an empty field takes away again
    typeInto("user.name", "Someone")
    test.key("Return")
    idle()
    test.match(state().config["user.name"], "Someone", "the name of this repository's commits")
    typeInto("user.name", "")
    test.key("Return")
    idle()
    test.match(state().config["user.name"], nil, "an empty name takes it away")
    git(work, "config", "user.name", "Tester")
    refresh()

    -- the remotes: Add remote, whose line leaves out the URL's password, a URL edited in place, and Remove, which asks first
    typeInto("remoteName", "backup")
    typeInto("remoteUrl", "https://me:secret@example.invalid/backup.git")
    click("addRemote")
    idle()
    test.match({ state().remotes.backup, state().notice }, { "https://me:secret@example.invalid/backup.git", "Added the remote backup, at https://example.invalid/backup.git." },
      "Add remote adds it, and its line leaves out the password")
    typeInto("remoteUrl:backup", "https://example.invalid/other.git")
    test.key("Return")
    idle()
    test.match(state().remotes.backup, "https://example.invalid/other.git", "a remote's URL changes in place")
    clickAndAnswer("removeRemote:backup", { buttons = { "Remove", "Cancel" } })
    test.match(state().remotes, { origin = remote }, "Remove forgets the remote")

    -- the upstream: the remote branch that the branch follows, chosen from the remote's branches, or none
    click("upstream")
    test.choose("origin")
    test.choose(main)
    idle()
    test.match(state().upstream, "origin/" .. main, "the branch follows the chosen remote branch")
    click("upstream")
    test.choose("None")
    idle()
    test.match(state().upstream, nil, "None follows none")

    -- the options: each Git's default until it is chosen
    click("option:fetch.prune")
    test.choose("true")
    idle()
    test.match(state().config["fetch.prune"], "true", "an option sets its key")
    click("option:fetch.prune")
    -- the menu opens on the chosen entry, and the test chooses by going down, so it goes up to the first entry before
    for _ = 1, #test.menu() do
      test.key("Up")
    end
    test.choose("Git's default")
    idle()
    test.match(state().config["fetch.prune"], nil, "Git's default takes it away")

    -- every setting: Add, a value edited in place, and Remove; the sections above fold, so its rows show in the panel
    for _, section in ipairs({ "remotes", "identity", "branch", "options" }) do
      click(section .. ":heading")
    end
    typeInto("configKey", "example.thing")
    typeInto("configValue", "one")
    click("addConfig")
    idle()
    test.match(state().config["example.thing"], "one", "Add sets a key")
    typeInto("configValue:example.thing", "two")
    test.key("Return")
    idle()
    test.match(state().config["example.thing"], "two", "a value changes in place")
    clickAndAnswer("removeConfig:example.thing", { title = "Remove example.thing", buttons = { "Remove", "Cancel" } })
    test.match(state().config["example.thing"], nil, "Remove takes it away")

    -- an emptied value takes its key away too, after the same question; Cancel keeps both
    typeInto("configKey", "example.other")
    typeInto("configValue", "three")
    click("addConfig")
    idle()
    for _, key in ipairs({ "Escape", "Return" }) do
      typeInto("configValue:example.other", "")
      test.key("Return")
      test.waitUntil(function()
        return test.dialog() ~= nil
      end, 20, "the question of an emptied value")
      test.match(test.dialog().title, "Remove example.other", "the question of an emptied value")
      test.key(key)
      idle()
      test.match(state().config["example.other"], key == "Escape" and "three" or nil, key .. " after an emptied value")
    end

    -- submodules: one that git added shows with its state; Update sets up one that is not; Remove takes it away with its folder and its
    -- copy of the repository. git refuses to copy a local repository into a submodule unless it is told to, so the test adds it with its own git
    local lib, libWork = root .. "lib.git", root .. "lib/"
    git(root, "init", "-q", "--bare", lib)
    git(root, "clone", "-q", lib, libWork)
    identify(libWork)
    -- no line end, which git for Windows would write as CRLF in the submodule's checkout
    write(libWork .. "lib.lua", "return {}")
    git(libWork, "add", "lib.lua")
    git(libWork, "commit", "-q", "-m", "Lib")
    git(libWork, "push", "-q", "origin", "HEAD")
    git(work, "-c", "protocol.file.allow=always", "submodule", "add", "-q", "--", lib, "deps/lib")
    refresh()
    test.match(state().submodules, { { name = "deps/lib", path = "deps/lib", url = lib, state = "Up to date" } }, "a submodule shows with its state")
    git(work, "submodule", "deinit", "-q", "-f", "--", "deps/lib")
    refresh()
    test.match(state().submodules, { { state = "Not set up" } }, "a submodule that is not set up")
    click("updateSubmodule:deps/lib")
    idle()
    test.match({ state().submodules, test.call("fs.read", work .. "deps/lib/lib.lua") }, { { { state = "Up to date" } }, "return {}" }, "Update sets it up")
    clickAndAnswer("removeSubmodule:deps/lib", { buttons = { "Remove", "Cancel" } })
    test.match({ state().submodules, test.call("fs.info", work .. "deps/lib"), test.call("fs.info", work .. ".git/modules/deps/lib") }, { {}, nil, nil },
      "Remove takes it away, with its folder and its copy of the repository")

    -- Add submodule runs git submodule add; git's answer, such as its refusal of a local repository, goes to the log
    typeInto("submoduleUrl", lib)
    typeInto("submodulePath", "deps/again")
    click("addSubmodule")
    idle()
    if #state().submodules == 0 then
      assert(state().notice:find("transport 'file' not allowed", 1, true), "git's refusal goes to the log")
    else
      test.match(state().submodules, { { path = "deps/again", url = lib } }, "Add submodule adds it")
    end

    click("back")
    test.match(state().settings, false, "Back shows the tabs")

    -- Cancel stops a long command, and says so in one line: a fetch over an ssh that answers late
    git(work, "config", "core.sshCommand", "sleep 5 #")
    git(work, "remote", "set-url", "origin", "ssh://example.invalid/game.git")
    refresh()
    tab(2)
    click("fetch")
    -- the panel may read the repository first, as the changes above reach its watch late on some systems
    test.waitUntil(function() return state().busy == "Fetching" end, 20, "a long command shows")
    click("cancel")
    idle()
    test.match({ state().busy, state().notice }, { nil, "Fetching was stopped." }, "Cancel stops it")

    -- a repository without a remote has nowhere to push to, until a terminal adds one, which shows by itself
    local lone = root .. "lone/"
    assert(test.call("fs.makeFolder", lone))
    git(lone, "init", "-q")
    git(lone, "config", "user.name", "Tester")
    git(lone, "config", "user.email", "tester@example.com")
    git(lone, "commit", "-q", "--allow-empty", "-m", "Lone")
    test.call("git.setFolder", lone)
    idle()
    test.match({ state().pushTo, state().ahead }, { nil, 0 }, "a repository without a remote")
    git(lone, "remote", "add", "origin", remote)
    test.waitUntil(function()
      return state().pushTo ~= nil
    end, 6, "a remote that a terminal added")
    test.match({ state().pushTo, state().ahead }, { "origin/" .. state().branch, 1 }, "its commits can be pushed then")

    -- files that the tool merges, which editor_c says: a pull whose sides changed neighbouring lines, where git stops, is merged by itself
    local ours, theirs = root .. "ours/", root .. "theirs/"
    assert(test.call("fs.makeFolder", theirs))
    git(theirs, "init", "-q")
    identify(theirs)
    local function list(folder, a, b, c)
      write(folder .. "sizes.list", ("a %s\nb %s\nc %s\n"):format(a, b, c))
    end
    local function commitList(folder, a, b, c)
      list(folder, a, b, c)
      git(folder, "add", "-A")
      git(folder, "commit", "-q", "-m", ("%s %s %s"):format(a, b, c))
    end
    local function sizes()
      return test.call("fs.read", ours .. "sizes.list")
    end
    commitList(theirs, 1, 1, 1)
    git(root, "clone", "-q", theirs, ours)
    identify(ours)
    commitList(theirs, 2, 1, 1)
    commitList(ours, 1, 2, 1)
    test.call("git.setFolder", ours)
    idle()
    tab(2)
    click("pull")
    idle()
    test.match({ sizes(), state().conflicts, state().merging, state().notice },
      { "a 2\nb 2\nc 1\n", {}, true, "Pulled. Both sides changed the same files, which are merged now: commit the merge in Changes." }, "the tool merges its files")
    tab(1)
    click("commit")
    idle()
    test.match({ state().merging, git(ours, "status", "--porcelain") }, { false, "" }, "and Commit commits the merge")

    -- the values that both sides changed show, each with both to click, and the last choice resolves the file
    commitList(theirs, 2, 5, 5)
    commitList(ours, 9, 6, 6)
    refresh()
    tab(2)
    click("pull")
    idle()
    test.match(state(), { conflicts = { "sizes.list" }, clashes = { { label = "b", mine = "b 6", theirs = "b 5" }, { label = "c", mine = "c 6", theirs = "c 5" } } },
      "what both sides changed shows")
    test.match(state().rects["resolved:sizes.list"], nil, "a file that the tool merges has no Mark resolved")
    test.match(tooltip("mine:sizes.list"), "Keep yours of each value below, with the rest of both sides", "what Keep mine does of such a file")
    -- a click on the left or the right half of a clash's two values
    local function choose(key, half)
      local place, rect = test.rect(gitPanel), state().rects["clash:sizes.list:" .. key]
      test.click(place.x + rect.x + rect.width * (half == "mine" and 0.25 or 0.75), place.y + rect.y + rect.height / 2)
      idle()
    end
    choose("b", "theirs")
    test.match(state(), { conflicts = { "sizes.list" }, clashes = { { label = "b", pick = "theirs" }, { label = "c" } } }, "one of two is chosen")
    choose("c", "mine")
    test.match({ sizes(), state().conflicts, state().notice }, { "a 9\nb 5\nc 6\n", {}, "sizes.list is resolved." }, "the last choice resolves the file")
    tab(1)
    click("commit")
    idle()

    -- a pull in a terminal shows its clashes too, until someone mends the file by hand
    commitList(theirs, 3, 5, 6)
    commitList(ours, 4, 5, 6)
    test.call("process.run", { "git", "pull", "-q", "--no-rebase" }, ours, {}, "")
    refresh()
    test.match(state().clashes, { { label = "a", mine = "a 4", theirs = "a 3" } }, "a terminal's conflict shows its clashes")
    list(ours, 7, 5, 6)
    refresh()
    test.match(state(), { conflicts = { "sizes.list" }, clashes = {} }, "a file mended by hand is left as it is")
    click("resolved:sizes.list")
    idle()
    test.match({ sizes(), state().conflicts }, { "a 7\nb 5\nc 6\n", {} }, "Mark resolved keeps it")
    tab(1)
    click("commit")
    idle()

    -- after a switch, the uncommitted changes are the user's side
    local first = state().branch
    git(ours, "switch", "-q", "-c", "side")
    commitList(ours, 8, 5, 6)
    git(ours, "switch", "-q", first)
    list(ours, 9, 5, 7)
    refresh()
    tab(4)
    clickAndAnswer("switch:side")
    test.match(state(), { branch = "side", clashes = { { label = "a", mine = "a 9", theirs = "a 8" } } }, "a switch's clashes")
    click("mine:sizes.list")
    idle()
    test.match({ sizes(), state().conflicts, letters(), git(ours, "stash", "list") }, { "a 9\nb 5\nc 7\n", {}, { ["sizes.list"] = "M" }, "" },
      "Keep mine keeps the user's of each, with the rest of both sides")

    -- once the editor is disabled, nothing merges its files, so the same conflict is the user's to mend, and a commit asks of no unsaved file
    git(ours, "add", "-A")
    git(ours, "commit", "-q", "-m", "9 5 7")
    git(ours, "switch", "-q", first)
    commitList(theirs, 5, 5, 6)
    test.call("process.run", { "git", "pull", "-q", "--no-rebase" }, ours, {}, "")
    refresh()
    test.match(state(), { conflicts = { "sizes.list" }, clashes = { { label = "a", mine = "a 7", theirs = "a 5" } } }, "a conflict that the editor merges")
    test.call("editor_c.edit", "sizes.list", "never saved\n")
    test.call("editor_c.leave")
    test.wait()
    idle()
    test.match(state(), { conflicts = { "sizes.list" }, clashes = {} }, "the conflict without the editor")
    list(ours, 6, 5, 6)
    click("resolved:sizes.list")
    idle()
    tab(1)
    click("commit")
    idle()
    test.match({ sizes(), state().conflicts, state().merging, test.dialog() == nil }, { "a 6\nb 5\nc 6\n", {}, false, true }, "the merge without the editor")

    -- a folder with a repository that git does not read says why, and makes none over it
    local broken = root .. "broken/"
    assert(test.call("fs.makeFolder", broken))
    write(broken .. ".git", "gitdir: ../nowhere\n")
    test.call("git.setFolder", broken)
    idle()
    test.match({ state().found, state().rects.make == nil, state().rects.retry ~= nil }, { false, true, true }, "a repository that git does not read")

    test.call("git.setFolder", "")
    test.call("files.setFolder", "")
    test.call("fs.remove", root)
  end,
}
