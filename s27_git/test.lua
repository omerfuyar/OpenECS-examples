-- the Git panel on a repository that the test makes in a temporary folder, as a user does: Make a repository with a remote's URL, the
-- changes as a tree of folders, a commit of the ticked files, a push, a pull of another clone's commit, a pull that stops on a conflict and
-- its resolution, a new branch, and a switch whose changes clash, aborted and then resolved; .gitignore from a change's menu; and Settings:
-- the identity, the remotes, the upstream, the options, every setting, and submodules; the files panel marks each change; editor_c, in C,
-- gives the handlers that save its files before a commit and open a file at a double click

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

    -- .gitignore opens in the code editor, made first when it is not there
    assert(test.call("fs.remove", work .. ".gitignore"))
    click("gitignore")
    test.match({ test.call("editor_c.seen").opened, test.call("fs.read", work .. ".gitignore") }, { ".gitignore", "" }, ".gitignore opens, made empty")
    git(work, "checkout", "-q", "--", ".gitignore")
    refresh()

    -- Settings shows in place of the tabs, and Back goes back
    click("settings")
    test.match(state().settings, true, "Settings shows the repository's settings")
    local box = test.rect(gitPanel)
    local heading = state().rects.settings
    test.match(heading, nil, "Settings has no Settings button")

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
    click("removeConfig:example.thing")
    idle()
    test.match(state().config["example.thing"], nil, "Remove takes it away")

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

    test.call("git.setFolder", "")
    test.call("files.setFolder", "")
    test.call("fs.remove", root)
  end,
}
