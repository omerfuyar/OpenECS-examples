-- what comes from outside and goes back, of every type, and every way a call ends, for functions in Lua and in C that Lua and C call
return {
  preset = "preset_test.lua",
  run = function(test)
    -- starts a call and gives what it ends with: ended, how often, and what done got
    local function start(remote, name, arguments)
      local call = { ended = 0 }

      test.call(remote .. ".call", name, arguments, function(result, why)
        call.ended += 1
        call.result, call.why = result, why
      end)

      return call
    end

    local function check(remote, echo)
      local name = ("%s from %s"):format(echo, remote)
      local values = {
        on = true, count = -7, big = 9007199254740992, ratio = 0.5, exact = 0.1, tint = "#102030FF", text = "çay ☕", bytes = "a\0b",
        any = { 1, "two", three = { true } }, point = { x = 1.5, y = -2, marks = { 3, 4 } },
      }

      -- each value comes back as it went, a colour as the core writes it
      local call = start(remote, echo .. ".back", values)
      test.match({ call.ended, call.why }, { 1, nil }, name)
      test.match(call.result, values, name)
      call = start(remote, echo .. ".back", { on = false, count = 1, big = 2, ratio = 3, exact = 4, tint = "red", text = "", bytes = "", point = values.point })
      test.match({ call.why }, { ("the argument 'tint' of '%s.back' is not of the type color"):format(echo) }, name)
      call = start(remote, echo .. ".back", { count = 1, big = 2, ratio = 3, exact = 4, tint = "#AABBCC", text = "", bytes = "", point = values.point })
      test.match({ call.ended, call.why, call.result.on, call.result.any }, { 1, nil, false, nil }, name .. ": a bool and a value that are left out")

      -- several results come by their names, the function's own as result
      call = start(remote, echo .. ".measure", { "tea", suffix = nil })
      test.match(call.result, { result = "tea", length = 3, half = { x = 1.5, y = 0.5, marks = { 1, 2 } } }, name)
      test.match(call.result.half.other, nil, name .. ": only a struct's own fields")

      -- a call ends once, however its function ends it
      call = start(remote, echo .. ".finish", { "now" })
      test.match(call, { ended = 1, result = "now" }, name)
      call = start(remote, echo .. ".finish", { "twice" })
      test.match(call, { ended = 1, result = "first" }, name)
      call = start(remote, echo .. ".finish", { "fail" })
      test.match(call, { ended = 1, why = "it failed" }, name)
      call = start(remote, echo .. ".finish", { "refuse" })
      test.match(call, { ended = 1, why = "it does not start" }, name)

      -- a misuse is the call's: the function's plugin goes on
      call = start(remote, echo .. ".finish", { "misuse" })
      test.match(call, { ended = 1, why = "it is misused" }, name)
      test.match(test.misuses(), { "it is misused" }, name)

      -- a call waits for its function's done
      call = start(remote, echo .. ".finish", { "later" })
      test.wait()
      test.match(call.ended, 0, name .. ": a call that waits")
      test.call(echo .. ".answer")
      test.match(call, { ended = 1, result = "late" }, name)
    end

    for _, remote in ipairs({ "remote", "remote_c" }) do
      check(remote, "echo")
      check(remote, "echo_c")
    end

    test.match(test.errors(), {}, "the errors of calls that fail")

    -- a Lua function that breaks, or gives another type than its signature says, fails its call too
    local call = start("remote", "echo.finish", { "raise" })
    test.match({ call.ended, call.why:match("it broke$") }, { 1, "it broke" }, "a function that raises an error")
    test.match(#test.errors(), 1, "the error, with its stack trace, in the log")
    call = start("remote", "echo.wrong")
    test.match(call, { ended = 1, why = "what 'echo.wrong' gave as 'result' is not of the type int" }, "a result of another type")

    -- a done that gives another type is a mistake of the plugin, which the core reports; a reason that is no text ends the call too, and is told so
    test.misuses()
    local GOT = "the done of 'echo.finish' got other values than its signature void(string, keep fn<void(string, string)>, out string) says"
    call = start("remote", "echo.finish", { "wrong" })
    test.match(call, { ended = 1, why = "what 'echo.finish' gave as 'way' is not of the type string" }, "a done with another type")
    test.match(test.misuses(), { GOT }, "which is a mistake")
    call = start("remote", "echo.finish", { "vague" })
    test.match(call, { ended = 1, why = "'echo.finish' failed, but what it gave as the reason is not a text" }, "a done whose reason is no text")
    test.match(test.misuses(), { GOT }, "which is a mistake too")
    call = start("remote", "echo.finish", { "silent" })
    test.match(call, { ended = 1, why = "'echo.finish' failed, but what it gave as the reason is not a text" }, "a function that says with no text why it does not start")

    -- a call whose function's plugin is disabled ends, as does one whose own plugin is; nobody else calls their functions again
    local waiting = { start("remote", "echo_c.finish", { "later" }), start("remote_c", "echo_c.finish", { "later" }) }
    test.call("echo.disable", "echo_c")
    test.wait()
    test.match({ waiting[1], waiting[2] }, {
      { ended = 1, why = "the plugin of the function was disabled" }, { ended = 1, why = "the plugin of the function was disabled" },
    }, "the calls of a disabled plugin's function")
    test.match(start("remote", "echo_c.finish", { "now" }).why, "no function 'echo_c.finish' is offered outside the tool", "a disabled plugin's function")

    waiting = { start("remote_c", "echo.finish", { "later" }), start("remote", "echo.finish", { "later" }) }
    test.call("echo.disable", "remote_c")
    test.wait()
    test.match({ waiting[1], waiting[2].ended }, { { ended = 1, why = "the plugin that called is disabled" }, 0 }, "the calls of a disabled plugin")
    test.call("echo.answer")
    test.match({ waiting[1].ended, waiting[2].ended }, { 1, 1 }, "the calls of the others go on")

    test.call("echo.enable", "echo_c")
    test.wait()
    test.match(start("remote", "echo_c.finish", { "now" }), { ended = 1, result = "now" }, "a plugin that is enabled again")
  end,
}
