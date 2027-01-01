-- the video opens paused at its start with its first frame; Space plays it, Right goes forward, and it stops at its end
return {
  preset = "preset.lua",
  run = function(test)
    -- video registers the files it plays as a kind of fs's (OpenECS-std DESIGN 10)
    test.match(test.call("fs.kindOf", "intro.MPG"), { name = "video", label = "Video" }, "video's kind")

    -- a path may hold any letters
    local other = "examples/s21_video/player/ignore.görüntü ▶.mpg"
    assert(test.call("fs.write", other, (assert(test.call("fs.read", "examples/s21_video/player/sample.mpg")))))
    local video = assert(test.call("video.open", other))

    -- a program that Lua starts meanwhile does not get the video's file, which on Windows nobody could remove until the program ended
    local program = assert(io.popen(jit.os == "Windows" and "ping -n 3 127.0.0.1" or "sleep 1"))
    assert(video)
    video = nil
    collectgarbage()
    collectgarbage()
    test.match({ test.call("fs.remove", other) }, { true }, "the file of a closed video goes while the program runs")
    program:close()

    local function state()
      return test.session().workspaces[1].windows[1].panels[1].state
    end

    local start = state()
    test.match(start, { playing = false, time = 0, width = 160, height = 120 }, "the video at start")
    assert(math.abs(start.duration - 2) < 0.1, "a video of two seconds, not " .. start.duration)

    -- the first frame shows before it plays: the middle of the panel is not its background
    local panel = test.rect(1)
    assert(test.pixel(panel.x + panel.width / 2, panel.y + (panel.height - 40) / 2) ~= test.setting("ecs.colorPanel"):sub(1, 7), "the first frame")

    test.key("Space")
    test.wait(0.5)
    local played = state()
    assert(played.playing and played.time > 0.2, ("playing for half a second: %s at %.2f"):format(tostring(played.playing), played.time))

    -- Right goes half a second forward, and the video plays to its end, where it stops
    test.key("Right")
    assert(state().time > played.time + 0.4, "half a second forward")
    test.wait(2)
    test.match(state(), { playing = false }, "at its end")
  end,
}
