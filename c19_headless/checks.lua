-- what both tools show in a panel: the words of the files that the command line named and of dropped ones, and why a file has none
return function(test)
  local function waitForCounts(count)
    local files

    test.waitUntil(function()
      files = test.panel(1).test
      local counted = 0

      for _, file in ipairs(files) do
        counted += (file.words or file.why) and 1 or 0
      end

      return counted == count
    end, 10, "the files' words")

    return files
  end

  -- a file of the command line comes with its full path, whatever folder the command line was given in
  local files = waitForCounts(2)
  test.match(files[1].words, 5, "the letter's words")
  test.match(files[1].path:find("^/") ~= nil or files[1].path:find("^%a:/") ~= nil, true, "the path of a file of the command line: " .. files[1].path)
  test.match({ files[2].words == nil, type(files[2].why) }, { true, "string" }, "a file that is not there")

  local rect = test.rect(1)
  test.dropFiles(rect.x + rect.width / 2, rect.y + rect.height / 2, { files[1].path })
  test.match(waitForCounts(3)[3], files[1], "a dropped file")
  test.match(test.panel(1).fault, nil, "the panel's fault")
end
