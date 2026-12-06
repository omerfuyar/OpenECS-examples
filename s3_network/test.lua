-- a typed line goes to the server, which sends it back in capitals; a line that starts with /udp goes and comes back in datagrams

-- waits up to 5 seconds until a function gives true
local function waitUntil(test, done)
  for _ = 1, 100 do
    if done() then
      return
    end

    test.wait(0.05)
  end
end

-- waits until the log ends with a line, and gives the log
local function waitFor(test, line)
  local log

  for _ = 1, 100 do
    test.wait(0.05)
    log = test.session().pluginState.echo.state.log

    if log[#log] == line then
      break
    end
  end

  return log
end

return {
  preset = "preset.lua",
  run = function(test)
    local function state()
      return test.session().pluginState.echo.state
    end

    -- the connection is made in the background, while the test waits
    waitUntil(test, function() return state().connected end)
    test.text("hello")
    test.key("Return")
    test.match(waitFor(test, "< HELLO"), { "Listening on port 47200", "> hello", "< HELLO" })

    test.text("/udp hi")
    test.key("Return")
    test.match(waitFor(test, "< udp HI"), { "Listening on port 47200", "> hello", "< HELLO", "> udp hi", "< udp HI" })

    -- the TLS connection to the plain server fails its handshake
    waitUntil(test, function() return state().tls == -1 end)
    test.match(state().tls, -1, "the TLS connection")
    test.match(state().tlsError:find("TLS handshake failed", 1, true) ~= nil, true, "the TLS connection's error")

    -- the TLS server, whose certificate the client trusts, sends back in capitals what the client sent
    waitUntil(test, function() return state().secure == "SECRET" end)
    test.match(state().secure, "SECRET", "the TLS server's answer")

    -- the server on 127.0.0.1 took a free port from 49152 to 65535, which port told, and the client reached it there
    test.match(state().localPort >= 49152 and state().localPort <= 65535, true, "the free port")
    waitUntil(test, function() return state().localAnswer == "local" end)
    test.match(state().localAnswer, "local", "the local server's answer")
    -- the watched client took the answer when it arrived, as the timer no longer reads it
    test.match(state().localTold >= 1, true, "the watch told that the answer arrived")

    -- each small message arrives on its own, as net sends each write at once: of the 40 after the 20th, about 10 arrivals came when each
    -- waited for the last to be acknowledged, and 40 with each sent at once
    waitUntil(test, function() return state().quietGot == 60 end)
    test.match(state().quietGot, 60, "every small message arrived: " .. state().quietSent .. " sent")
    test.match(state().quietTold >= 25, true, "they arrived one by one: " .. state().quietTold .. " arrivals of 40")
    test.match(type(state().badHost) == "string" and state().badHost ~= "", true, "why a host that does not resolve cannot listen")
  end,
}
