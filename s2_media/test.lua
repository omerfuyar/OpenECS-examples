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

    -- a sound of 4 seconds, whose second half is loud: its peaks, and a voice that moves in it and tells where it is
    local ffi = require("ffi")
    local RATE = 8000
    local samples = ffi.new("float[?]", 4 * RATE)
    for i = 2 * RATE, 4 * RATE - 1 do
      samples[i] = i % 2 == 0 and 0.5 or -0.5
    end
    local long = assert(test.call("mixer.newSound", 1, RATE, ffi.string(samples, ffi.sizeof(samples))))
    local function peaks(from, till, count)
      local bytes, list = test.call("mixer.peaks", long, from, till, count), {}
      local floats = ffi.cast("const float *", bytes)
      for i = 1, #bytes / 4 do
        list[i] = floats[i - 1]
      end
      return list
    end
    test.match({ peaks(0, 4, 4), peaks(1.5, 2.5, 2), peaks(-1, 5, 3), #peaks(0, 4, 0) }, { { 0, 0, 0.5, 0.5 }, { 0, 0.5 }, { 0, 0.5, 0.5 }, 0 }, "a sound's peaks")
    local voice = test.call("mixer.play", long, 1, false)
    test.call("mixer.seek", voice, 3)
    test.wait(0.3)
    local at = test.call("mixer.position", voice)
    test.match({ at > 3, at < 4 }, { true, true }, "a voice that was moved to 3 seconds, at " .. at)
    test.call("mixer.seek", voice, 1)
    test.match(math.abs(test.call("mixer.position", voice) - 1) < 0.1, true, "and moved back")
    test.call("mixer.seek", voice, 3.9)
    test.waitUntil(function()
      return not test.call("mixer.playing", voice)
    end, 5, "the voice's end")
    test.match(test.call("mixer.position", voice), 0, "the position of a voice that has ended")
    voice = test.call("mixer.play", long, 1, true)
    test.call("mixer.seek", voice, 3.9)
    test.wait(0.5)
    at = test.call("mixer.position", voice)
    test.match({ at >= 0, at < 3 }, { true, true }, "a voice that loops starts again, at " .. at)
    test.call("mixer.stop", voice)

    -- S writes the picture to a PNG file and reads it back
    test.key("S")
    test.match(state().saved, true, "the picture written and read again")

    -- a path may hold any letters
    local tune = "examples/s2_media/media/ignore.şarkı ♪.wav"
    assert(test.call("fs.write", tune, (assert(test.call("fs.read", "examples/s2_media/media/click.wav")))))
    assert(test.call("audio.load", tune))
    test.call("fs.remove", tune)

    -- encode gives the bytes of such a file, which decode reads: a picture of a red and a half transparent blue pixel, and one that no JPG keeps clear
    local pixels = string.char(0, 0, 255, 255, 255, 0, 0, 128)
    local picture = test.call("draw.newImage", 2, 1, pixels)

    for format, start in pairs({ png = "\x89PNG", bmp = "BM", tga = "\0\0", jpg = "\xff\xd8\xff", JPEG = "\xff\xd8\xff" }) do
      local bytes = assert(test.call("image.encode", picture, format))
      local width, height = test.call("draw.imageSize", assert(test.call("image.decode", bytes, 1)))
      test.match({ bytes:sub(1, #start), width, height }, { start, 2, 1 }, "the picture as " .. format)
    end

    test.match(test.call("draw.imagePixels", test.call("image.decode", test.call("image.encode", picture, "png"), 1)), pixels, "the picture's pixels as a PNG file's")

    -- an image says how it is stretched, smooth when it is made
    local filter = picture:filter()
    picture:setFilter("nearest")
    test.match({ filter, picture:filter() }, { "linear", "nearest" }, "the picture's filter")

    -- thumbnails are read in the background: a larger picture is made smaller, its pixels blended by their alpha, a smaller one keeps its size, and
    -- an SVG file is drawn as large as asked. The strip is 64 by 32 pixels: columns of white, and of a black that is clear and leaves no trace
    local strip = "examples/s2_media/media/ignore.strip.png"
    assert(test.call("image.save", test.call("draw.newImage", 64, 32, (string.char(255, 255, 255, 255) .. string.char(0, 0, 0, 0)):rep(64 * 16)), strip))
    local got = {}
    local function read(name, path, side)
      assert(test.call("image.loadThumbnail", path, side, function(picture, why)
        got[name] = { why = why }
        if picture then
          -- the pixel in the middle: blue, green, red and alpha
          local width, height = picture:size()
          local at = (math.floor(height / 2) * width + math.floor(width / 2)) * 4
          got[name] = { size = { width, height }, color = { picture:pixels():byte(at + 1, at + 3) }, alpha = picture:pixels():byte(at + 4) }
        end
      end))
    end
    read("small", strip, 16)
    read("same", strip, 100)
    read("drawing", "examples/s2_media/media/note.svg", 100)
    read("missing", strip .. ".none", 16)
    test.waitUntil(function()
      return got.small and got.same and got.drawing and got.missing
    end, 5, "the thumbnails")
    test.match(got, { small = { size = { 16, 8 }, color = { 255, 255, 255 } }, same = { size = { 64, 32 } } }, "the thumbnails")
    test.match({ math.abs(got.small.alpha - 128) < 3, math.max(unpack(got.drawing.size)) }, { true, 100 }, "the blended alpha, and the drawing's side")
    test.match({ got.missing.size == nil, got.missing.why:find("Cannot read the image", 1, true) == 1 }, { true, true }, "why a missing file has none")

    -- a file's own size, without its pixels; an SVG file's is in pixels at 96 dots per inch
    test.match({ { test.call("image.size", strip) }, { test.call("image.size", "examples/s2_media/media/spinner.gif") } }, { { 64, 32 }, { 32, 32 } }, "the sizes of files")
    test.match({ test.call("image.size", "examples/s2_media/media/note.svg") }, { test.call("image.load", "examples/s2_media/media/note.svg", 1):size() }, "an SVG file's size")
    local width, height, whyNot = test.call("image.size", "examples/s2_media/test.lua")
    test.match({ width == nil, height == nil, whyNot:find("Cannot read the image", 1, true) == 1 }, { true, true, true }, "why a file has no size")

    -- an Aseprite file: two frames of two pixels, of a red layer under a green one of half the opacity. The second frame is the first one's cels again, the
    -- green one a pixel further, so half of it is outside
    do
      local function u16(n)
        return string.char(n % 256, math.floor(n / 256) % 256)
      end
      local function u32(n)
        return u16(n % 65536) .. u16(math.floor(n / 65536))
      end
      local function chunk(kind, body)
        return u32(#body + 6) .. u16(kind) .. body
      end
      local function layer(opacity)
        return chunk(0x2004, u16(1) .. ("\0"):rep(10) .. string.char(opacity) .. ("\0"):rep(3) .. u16(1) .. "L")
      end
      -- pixels packed with zlib, in a block that holds them as they are; without pixels, the cel of the first frame
      local function cel(index, x, pixels)
        return chunk(0x2005, u16(index) .. u16(x) .. u16(0) .. "\255" .. u16(pixels and 2 or 1) .. ("\0"):rep(7)
          .. (pixels and u16(2) .. u16(1) .. "\120\1\1" .. u16(#pixels) .. u16(65535 - #pixels) .. pixels .. "\0\0\0\0" or u16(0)))
      end
      local function frame(milliseconds, chunks)
        local body = table.concat(chunks)
        return u32(#body + 16) .. u16(0xF1FA) .. u16(#chunks) .. u16(milliseconds) .. u16(0) .. u32(#chunks) .. body
      end
      local first = frame(250, { layer(255), layer(128), cel(0, 0, ("\255\0\0\255"):rep(2)), cel(1, 0, ("\0\255\0\255"):rep(2)) })
      local frames = first .. frame(50, { cel(0, 0), cel(1, 1) })
      local bytes = u32(#frames + 128) .. u16(0xA5E0) .. u16(2) .. u16(2) .. u16(1) .. u16(32) .. u32(1) .. ("\0"):rep(110) .. frames
      local path = "examples/s2_media/media/ignore.drawing.aseprite"
      assert(test.call("fs.write", path, bytes))
      -- an image's pixels are blue, green, red and alpha
      local RED, MIXED = "\0\0\255\255", "\0\128\127\255"
      test.match(test.call("fs.kindOf", path).name, "image", "an Aseprite file's kind")
      test.match({ test.call("image.size", path) }, { 2, 1 }, "its size")
      test.match(test.call("draw.imagePixels", assert(test.call("image.decode", bytes, 1))), MIXED .. MIXED, "its first frame")
      test.match(test.call("media.frames", path), { { seconds = 0.25, pixels = MIXED .. MIXED }, { seconds = 0.05, pixels = RED .. MIXED } }, "its frames")
      -- one whose first frame a program has written half of is an error, and no crash
      for length = 1, 127 + #first do
        test.match((test.call("image.decode", bytes:sub(1, length), 1)), nil, "a file cut at " .. length)
      end

      -- its frames in the background: all of them, why there are none, and frames that would take too much memory, which the header alone tells
      local function animate(contents)
        assert(test.call("fs.write", path, contents))
        assert(test.call("media.animate", path), "the file is read")
        test.waitUntil(function()
          return test.call("media.animated") ~= nil
        end, 5, "the frames are read")
        return test.call("media.animated")
      end
      test.match(animate(bytes), { count = 2, seconds = 0.25, why = "" }, "the frames, read in the background")
      test.match(animate(bytes:sub(1, 200)).count, 0, "a file cut short has none")
      local huge = animate(bytes:sub(1, 6) .. u16(1000) .. u16(1000) .. u16(1000) .. bytes:sub(13))
      assert(huge.count == 0 and huge.why:find("too large", 1, true), "frames too large together: " .. huge.why)
      test.call("fs.remove", path)
      test.match(test.call("media.animate", "examples/s2_media/media/note.svg"), false, "another image file has one picture")
    end

    -- a thumbnail that is stopped is not given: media raises an error if it is. It asks and stops at once, as a thumbnail that is read has no handle
    test.call("media.stop", strip)
    read("last", strip, 16)
    test.waitUntil(function()
      return got.last
    end, 5, "the thumbnail asked for after the stopped one")
    test.wait(0.1)
    test.match(test.errors(), {}, "the stopped thumbnail")

    -- thumbnail_c, in C, asks for the same file at two sizes, and each comes to its own place
    test.match({ test.call("thumbnail_c.add", strip, 16), test.call("thumbnail_c.add", strip, 100) }, { 1, 2 }, "the places of two thumbnails in C")
    test.waitUntil(function()
      return test.call("thumbnail_c.waiting") == 0
    end, 5, "the thumbnails in C")
    test.match({ { test.call("thumbnail_c.size", 1) }, { test.call("thumbnail_c.size", 2) } }, { { 16, 8 }, { 64, 32 } }, "the thumbnails in C")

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

    -- both plugins stop while each waits for a thumbnail: thumbnail_c takes its function back, media's does not run, and nothing is left of the
    -- pictures, as memory that is never freed fails the test
    test.call("thumbnail_c.add", strip, 16)
    test.call("media.leave")
    test.wait(0.3)
    test.match({ test.panel(1).fault, test.errors() }, { "the panel's type is missing", {} }, "the plugins that stopped while they waited")
    test.call("fs.remove", strip)
  end,
}
