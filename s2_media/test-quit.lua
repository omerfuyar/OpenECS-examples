-- a tool that quits while pictures are read in the background frees them: those being read finish, and give their image to a function whose
-- tool is stopping; the sanitizer of a Debug build finds one that is left
return {
  preset = "preset.lua",
  run = function(test)
    local side = 1024
    local path = "examples/s2_media/media/ignore.large.png"
    assert(test.call("image.save", test.call("draw.newImage", side, side, (string.char(255, 128, 0, 255) .. string.char(0, 0, 0, 0)):rep(side * side / 2)), path))

    for _ = 1, 8 do
      assert(test.call("image.loadThumbnail", path, 256, function(picture)
        KEPT = picture -- as a panel keeps the pictures that it shows
      end))
    end

    -- so the first ones are being read when the test, and the tool with it, ends
    test.wait(0.01)
  end,
}
