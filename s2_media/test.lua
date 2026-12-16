-- a click on the picture plays the sound, and a click beside it does not; tests play on SDL's dummy audio output
return {
  preset = "preset.lua",
  run = function(test)
    -- image and audio register the files they read as kinds of fs's, which tools such as the files panel ask, by their endings in any case
    -- (OpenECS-std DESIGN 10)
    test.match({ test.call("fs.kindOf", "media/note.SVG"), test.call("fs.kindOf", "media/tune.wav") },
      { { name = "image", label = "Image", view = "image" }, { name = "audio", label = "Sound", view = "sound" } }, "the kinds of the loaders")
    local function state()
      return test.session().workspaces[1].windows[1].panels[1].state
    end

    local panel = test.rect(1)
    test.click(panel.x + panel.width / 2, panel.y + panel.height / 2)
    test.click(panel.x + 3, panel.y + 3)
    test.match(test.panel(1), { title = "Media (1)" })
    test.match(state().smooth, true, "the frame's smooth corner")

    -- B plays a streamed tone of 0.3 seconds, which ends once it has played; the dummy output plays as fast as a real one
    test.key("B")
    test.match(math.abs(state().toneQueued - 0.3) < 0.01, true, "the stream's queued seconds")
    test.wait(1)
    test.match(state().tonePlaying, false, "the stream's end")

    -- E plays a tone of 0.3 seconds with an echo, which rings on for about 1.4 seconds after it
    test.key("E")
    test.wait(1)
    test.match(state().echoPlaying, true, "the echo, ringing after the tone")
    test.wait(1.5)
    test.match(state().echoPlaying, false, "the echo's end")

    -- V turns the reverb on for the tune, and off again after it
    test.key("V")
    test.match(state().reverb, true, "the reverb")

    -- T streams a tune of 1.5 seconds: audio reads half a second ahead, and goes on reading while it plays to its end
    test.key("T")
    test.match(math.abs(state().tuneQueued - 0.5) < 0.01, true, "the tune's queued seconds")
    test.wait(0.8)
    test.match(state().tunePlaying, true, "the tune, still playing after the first half second")
    test.key("M")
    test.match(state().muffled, true, "the muffled tune")
    test.wait(2)
    test.match(state().tunePlaying, false, "the tune's end")
    test.key("V")
    test.match(state().reverb, false, "the reverb off")

    -- S writes the picture to a PNG file and reads it back
    test.key("S")
    test.match(state().saved, true, "the picture written and read again")

    -- the probe on the note's stem is white and the other blue; two quarter turns swap them, and fading darkens the white one
    local function red(probe)
      return tonumber(probe:sub(2, 3), 16)
    end

    local probes = state().probes
    test.match({ red(probes[1]) > 200, red(probes[2]) < 100 }, { true, true }, "the stem and beside it")
    -- the spinner has eight frames of a tenth of a second, and moves on by itself
    local first = state().frame
    test.match({ state().frames, state().frameSeconds }, { 8, 0.1 }, "the GIF's frames")
    test.wait(0.35)
    test.match(state().frame ~= first, true, "the next frame")

    test.key("R")
    test.key("R")
    probes = state().probes
    test.match({ red(probes[1]) < 100, red(probes[2]) > 200 }, { true, true }, "the picture turned by half a turn")
    test.key("F")
    probes = state().probes
    test.match(red(probes[2]) > 100 and red(probes[2]) < 200, true, "the faded picture")
  end,
}
