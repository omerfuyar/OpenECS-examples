-- the checks of fs's recursive watch, which the Lua plugin watcher and the C plugin watcher_c pass alike: each watches a folder and the folders
-- inside it, and gives the changes it was told, by their paths in the folder, such as "a/b/deep.txt:added"; plugin is the plugin's name

local WINDOWS = package.config:sub(1, 1) == "\\"

return function(test, plugin)
  -- a relative path of fs starts at the executable's folder, so the folder's path is whole
  local root = test.call("fs.folder", "executable") .. "examples/s5_files/watched_" .. plugin .. "/"

  local function write(path, text)
    assert(test.call("fs.write", root .. path, text or "Some text.\n"))
  end

  -- fs removes a folder with all in it
  local function removeAll(path)
    test.call("fs.remove", path)
  end

  -- what the plugin was told since the watch began
  local told = {}
  local function look()
    for _, line in ipairs(test.call(plugin .. ".seen", #told + 1)) do
      told[#told + 1] = line
      told[line] = true
    end
  end

  -- waits up to 5 seconds for each change, as fs reads changes ten times a second
  local function waitFor(lines, message)
    for _ = 1, 100 do
      look()
      local all = true
      for _, line in ipairs(lines) do
        all = all and told[line] == true
      end
      if all then
        return
      end
      test.wait(0.05)
    end
    error(("%s: %s waits for %s, and was told %s"):format(plugin, message, table.concat(lines, ", "), table.concat(told, ", ")), 2)
  end

  -- lets nobody into a folder, or everyone in again; Windows has no such modes
  local function setMode(mode, path)
    if not WINDOWS then
      os.execute(("chmod -f %s '%s'"):format(mode, root .. path))
    end
  end

  -- a run that stopped early may have left the folder
  setMode("755", "closed")
  removeAll(root)
  removeAll(root:sub(1, -2) .. "_outside/")
  test.call("fs.makeFolder", root .. "a/b")
  test.call("fs.makeFolder", root .. ".hidden")
  test.call("fs.makeFolder", root .. "closed")
  setMode("000", "closed")
  local entered = not WINDOWS and io.open(root .. "closed") -- root enters every folder
  local closed = not WINDOWS and not entered

  if entered then
    entered:close()
  end

  test.match({ test.call(plugin .. ".start", root) }, { true }, plugin .. " watches the folder")

  -- a folder inside that cannot be watched, as nobody may enter it, says once that its changes are lost
  if closed then
    waitFor({ "closed/:overflow" }, "a folder that cannot be watched")
    setMode("755", "closed")
  end

  -- a change in a folder inside a folder that was there when the watch began
  write("a/b/deep.txt")
  waitFor({ "a/b/deep.txt:added" }, "a file written two folders down")

  -- what one write changes is told at once, not in parts that fs reads one after the other: nothing more comes of it later
  test.wait(0.3)
  look()
  told["a/b/deep.txt:changed"] = nil
  local file = assert(io.open(root .. "a/b/deep.txt", "wb"))
  file:write("Another text, which is longer.\n")
  file:close()
  waitFor({ "a/b/deep.txt:changed" }, "a file written in place")
  local count = #told
  test.wait(0.3)
  look()
  test.match(#told, count, plugin .. ": one write is told at once")

  -- a folder that is moved in with files and folders inside it already: each entry inside it is told as added, and it is watched
  local outside = root:sub(1, -2) .. "_outside/"
  test.call("fs.makeFolder", outside .. "inner")
  assert(test.call("fs.write", outside .. "one.txt", ""))
  assert(test.call("fs.write", outside .. "inner/two.txt", ""))
  assert(test.call("fs.move", outside, root .. "made"))
  waitFor({ "made:added", "made/one.txt:added", "made/inner:added", "made/inner/two.txt:added" }, "a folder moved in")
  write("made/inner/three.txt")
  waitFor({ "made/inner/three.txt:added" }, "a file written in the folder moved in")

  -- a folder that is removed with all in it, and made again at once, as git does when it switches branches: the watched folder is not gone,
  -- and the new folder is watched; inotify and Windows tell it as removed and added in its own folder, and reading folders again may not see it
  removeAll(root .. "a/")
  test.call("fs.makeFolder", root .. "a/b")
  test.wait(0.3)
  write("a/b/again.txt")
  waitFor({ "a/b/again.txt:added" }, "a file written in the folder made again")
  test.match(told[":gone"], nil, plugin .. ": the watched folder is not gone")

  -- a folder whose name starts with a dot is an entry, but what is in it is not watched: a change in it is not told, though one after it, in
  -- another folder, is
  write(".hidden/inside.txt")
  test.call("fs.makeFolder", root .. ".made")
  waitFor({ ".made:added" }, "a folder whose name starts with a dot")
  write(".made/inside.txt")
  write("a/after.txt")
  waitFor({ "a/after.txt:added" }, "a file written after the ones in the dot folders")
  test.match(told[".hidden/inside.txt:added"], nil, plugin .. ": a dot folder is not entered")
  test.match(told[".made/inside.txt:added"], nil, plugin .. ": a dot folder made later is not entered")

  -- more changes than the system keeps until fs reads them: some are lost, and the watch says so of its folder, whose owner reads it again;
  -- changes of two files in turn, as the system tells several equal ones once. Linux says how many it keeps, and Windows keeps 64 KiB of them
  local limit = io.open("/proc/sys/fs/inotify/max_queued_events")
  local most = limit and limit:read("*n") or 4000

  if limit then
    limit:close()
  end

  for i = 1, most + 100 do
    local file = assert(io.open(root .. "a/busy" .. i % 2, "w"))
    file:write("x")
    file:close()
  end
  waitFor({ ":overflow" }, "more changes than the system keeps")
  write("a/quiet.txt")
  waitFor({ "a/quiet.txt:added" }, "a file written after changes were lost")

  -- the watched folder itself, removed, is gone
  removeAll(root)
  waitFor({ ":gone" }, "the watched folder removed")
end
